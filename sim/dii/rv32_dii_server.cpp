#include "Vrv32_dii_endpoint_top.h"
#include "verilated.h"

#include <arpa/inet.h>
#include <cerrno>
#include <csignal>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <iostream>
#include <string>

#include <netinet/in.h>
#include <sys/socket.h>
#include <unistd.h>

namespace {
constexpr std::size_t kInstructionBytes = 8;
constexpr std::size_t kExecutionBytes = 88;
constexpr std::uint8_t kEndOfTrace = 0;
constexpr std::uint8_t kInstruction = 1;

bool recv_exact(int fd, std::uint8_t* data, std::size_t size) {
  std::size_t received = 0;
  while (received < size) {
    const ssize_t n = ::recv(fd, data + received, size - received, 0);
    if (n == 0) return false;
    if (n < 0) {
      if (errno == EINTR) continue;
      return false;
    }
    received += static_cast<std::size_t>(n);
  }
  return true;
}

bool send_exact(int fd, const std::uint8_t* data, std::size_t size) {
  std::size_t sent = 0;
  while (sent < size) {
    const ssize_t n = ::send(fd, data + sent, size - sent, 0);
    if (n == 0) return false;
    if (n < 0) {
      if (errno == EINTR) continue;
      return false;
    }
    sent += static_cast<std::size_t>(n);
  }
  return true;
}

std::uint32_t load_u32_le(const std::uint8_t* p) {
  return static_cast<std::uint32_t>(p[0]) |
         (static_cast<std::uint32_t>(p[1]) << 8) |
         (static_cast<std::uint32_t>(p[2]) << 16) |
         (static_cast<std::uint32_t>(p[3]) << 24);
}

void store_u64_le(std::uint8_t* p, std::uint64_t value) {
  for (unsigned i = 0; i < 8; ++i)
    p[i] = static_cast<std::uint8_t>((value >> (8 * i)) & 0xffu);
}

void reset_dut(Vrv32_dii_endpoint_top* top) {
  top->clk = 0;
  top->ext_irq = 0;
  top->dii_insn = 0;
  top->reset_n = 1;
  top->eval();
  top->reset_n = 0;
  top->eval();
  top->clk = 1;
  top->eval();
  top->clk = 0;
  top->eval();
  top->reset_n = 1;
  top->eval();
}

void execute_instruction(Vrv32_dii_endpoint_top* top,
                         std::uint32_t instruction,
                         std::uint64_t rvfi_order,
                         std::uint8_t response[kExecutionBytes]) {
  top->clk = 0;
  top->dii_insn = instruction;
  top->ext_irq = 0;
  top->eval();

  // Capture pre-edge architectural state and side effects.
  const std::uint64_t pc_before = top->pc_debug;
  const std::uint64_t rs1_data = top->rs1_data_debug;
  const std::uint64_t rs2_data = top->rs2_data_debug;
  const std::uint64_t rd_data = top->rd_data_debug;
  const std::uint64_t mem_addr = top->mem_addr_debug;
  const std::uint64_t mem_rdata = top->mem_rdata_debug;
  const std::uint64_t mem_wdata = top->mem_wdata_debug;
  const std::uint8_t rs1_addr = top->rs1_addr_debug;
  const std::uint8_t rs2_addr = top->rs2_addr_debug;
  const std::uint8_t rd_addr = top->rd_addr_debug;
  const std::uint8_t mem_rmask = top->mem_rmask_debug;
  const std::uint8_t mem_wmask = top->mem_wmask_debug;
  const std::uint8_t trap = top->trap_debug ? 1 : 0;

  // Commit exactly one single-cycle instruction.
  top->clk = 1;
  top->eval();
  const std::uint64_t pc_after = top->pc_debug;
  top->clk = 0;
  top->eval();

  // This test endpoint does not inject asynchronous interrupts. A synchronous
  // exception must not be mislabeled as an interrupt-handler instruction.

  std::memset(response, 0, kExecutionBytes);
  store_u64_le(response + 0, rvfi_order);
  store_u64_le(response + 8, pc_before);
  store_u64_le(response + 16, pc_after);
  store_u64_le(response + 24, instruction);
  store_u64_le(response + 32, rs1_data);
  store_u64_le(response + 40, rs2_data);
  store_u64_le(response + 48, rd_data);
  store_u64_le(response + 56, mem_addr);
  store_u64_le(response + 64, mem_rdata);
  store_u64_le(response + 72, mem_wdata);
  response[80] = mem_rmask;
  response[81] = mem_wmask;
  response[82] = rs1_addr;
  response[83] = rs2_addr;
  response[84] = rd_addr;
  response[85] = trap;
  response[86] = 0;  // halt: this endpoint does not autonomously halt
  response[87] = 0;  // intr: no asynchronous interrupt was injected
}
}  // namespace

int main(int argc, char** argv) {
  Verilated::commandArgs(argc, argv);
  if (argc != 2) {
    std::cerr << "usage: " << argv[0] << " <tcp-port>\n";
    return 2;
  }

  char* end = nullptr;
  const long port_value = std::strtol(argv[1], &end, 10);
  if (!end || *end != '\0' || port_value < 1 || port_value > 65535) {
    std::cerr << "invalid TCP port\n";
    return 2;
  }

  std::signal(SIGPIPE, SIG_IGN);
  const int server_fd = ::socket(AF_INET, SOCK_STREAM, 0);
  if (server_fd < 0) {
    std::perror("socket");
    return 1;
  }
  int reuse = 1;
  ::setsockopt(server_fd, SOL_SOCKET, SO_REUSEADDR, &reuse, sizeof(reuse));

  sockaddr_in address{};
  address.sin_family = AF_INET;
  address.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
  address.sin_port = htons(static_cast<std::uint16_t>(port_value));
  if (::bind(server_fd, reinterpret_cast<sockaddr*>(&address), sizeof(address)) < 0) {
    std::perror("bind");
    ::close(server_fd);
    return 1;
  }
  if (::listen(server_fd, 1) < 0) {
    std::perror("listen");
    ::close(server_fd);
    return 1;
  }

  std::cout << "READY " << port_value << std::endl;
  sockaddr_in client_address{};
  socklen_t client_length = sizeof(client_address);
  const int client_fd = ::accept(server_fd,
                                 reinterpret_cast<sockaddr*>(&client_address),
                                 &client_length);
  if (client_fd < 0) {
    std::perror("accept");
    ::close(server_fd);
    return 1;
  }

  auto* top = new Vrv32_dii_endpoint_top;
  reset_dut(top);
  std::uint64_t instruction_count = 0;
  std::uint64_t rvfi_order = 0;
  std::uint64_t reset_count = 0;

  std::uint8_t command[kInstructionBytes];
  std::uint8_t response[kExecutionBytes];
  while (recv_exact(client_fd, command, sizeof(command))) {
    const std::uint8_t rvfi_cmd = command[6];
    const std::uint32_t instruction = load_u32_le(command);

    if (rvfi_cmd == kEndOfTrace) {
      reset_dut(top);
      rvfi_order = 0;  // RVFI order restarts with each EndOfTrace stream.
      ++reset_count;
      continue;  // EndOfTrace is a reset command and has no execution packet.
    }
    if (rvfi_cmd != kInstruction) {
      std::cerr << "unsupported RVFI-DII command " << unsigned(rvfi_cmd) << "\n";
      delete top;
      ::close(client_fd);
      ::close(server_fd);
      return 1;
    }

    ++instruction_count;
    ++rvfi_order;  // Count execution events, including trapping instructions.
    execute_instruction(top, instruction, rvfi_order, response);
    if (!send_exact(client_fd, response, sizeof(response))) {
      std::cerr << "socket write failed\n";
      break;
    }
  }

  std::cout << "DII endpoint completed: instructions=" << instruction_count
            << " end_of_trace_resets=" << reset_count << std::endl;
  delete top;
  ::close(client_fd);
  ::close(server_fd);
  return 0;
}
