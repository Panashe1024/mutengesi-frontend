#include <winsock2.h>
#include <ws2bth.h>

#include "bluetooth_barcode_bridge.h"

#include <flutter/encodable_value.h>
#include <flutter/method_call.h>
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#include <iomanip>
#include <memory>
#include <mutex>
#include <sstream>
#include <string>
#include <thread>
#include <utility>
#include <vector>

namespace {

using flutter::EncodableList;
using flutter::EncodableMap;
using flutter::EncodableValue;
using flutter::MethodCall;
using flutter::MethodChannel;
using flutter::MethodResult;

constexpr wchar_t kChannelName[] = L"mutengesi/bluetooth_barcode_bridge";
constexpr wchar_t kServiceName[] = L"Mutengesi Barcode Bridge";
constexpr char kServiceUuidString[] = "2f4a1b7e-98c5-4d17-a93c-3b2506b4f5b2";
constexpr GUID kServiceGuid = {
    0x2f4a1b7e,
    0x98c5,
    0x4d17,
    {0xa9, 0x3c, 0x3b, 0x25, 0x06, 0xb4, 0xf5, 0xb2},
};

std::string NarrowFromWide(const std::wstring& value) {
  if (value.empty()) {
    return std::string();
  }

  const int size_needed =
      WideCharToMultiByte(CP_UTF8, 0, value.c_str(), -1, nullptr, 0, nullptr,
                          nullptr);
  if (size_needed <= 1) {
    return std::string();
  }

  std::string result(size_needed - 1, '\0');
  WideCharToMultiByte(CP_UTF8, 0, value.c_str(), -1, result.data(), size_needed,
                      nullptr, nullptr);
  return result;
}

std::wstring ReadComputerName() {
  wchar_t buffer[MAX_COMPUTERNAME_LENGTH + 1];
  DWORD size = MAX_COMPUTERNAME_LENGTH + 1;
  if (GetComputerNameW(buffer, &size) == 0) {
    return L"Windows PC";
  }
  return std::wstring(buffer, size);
}

std::string FormatBluetoothAddress(BTH_ADDR address) {
  std::ostringstream stream;
  stream << std::uppercase << std::hex << std::setfill('0');
  for (int shift = 40; shift >= 0; shift -= 8) {
    stream << std::setw(2) << ((address >> shift) & 0xFF);
    if (shift > 0) {
      stream << ':';
    }
  }
  return stream.str();
}

std::string BuildSocketErrorMessage(const std::string& prefix, int error_code) {
  std::ostringstream stream;
  stream << prefix << " (Windows error " << error_code << ").";
  return stream.str();
}

bool IsBluetoothLikelyOffError(int error_code) {
  switch (error_code) {
    case WSAEINVAL:
    case WSAENETDOWN:
    case WSAEADDRNOTAVAIL:
    case WSAEAFNOSUPPORT:
      return true;
    default:
      return false;
  }
}

std::string BuildBluetoothOffMessage(const std::string& action,
                                     int error_code) {
  std::ostringstream stream;
  stream << "Turn on Bluetooth on this PC, then try to " << action << " again.";
  if (error_code != 0) {
    stream << " (Windows error " << error_code << ").";
  }
  return stream.str();
}

void TrimLine(std::string* line) {
  if (line == nullptr) {
    return;
  }

  while (!line->empty() &&
         (line->back() == '\r' || line->back() == '\n' ||
          line->back() == ' ' || line->back() == '\t')) {
    line->pop_back();
  }

  while (!line->empty() &&
         (line->front() == ' ' || line->front() == '\t')) {
    line->erase(line->begin());
  }
}

}  // namespace

class BluetoothBarcodeBridge::Impl {
 public:
  Impl(flutter::BinaryMessenger* messenger, HWND window)
      : window_(window),
        local_device_name_(ReadComputerName()),
        channel_(std::make_unique<MethodChannel<EncodableValue>>(
            messenger,
            NarrowFromWide(std::wstring(kChannelName)),
            &flutter::StandardMethodCodec::GetInstance())) {
    WSADATA data{};
    if (WSAStartup(MAKEWORD(2, 2), &data) == 0) {
      winsock_ready_ = true;
    } else {
      last_error_ = "Windows Bluetooth networking could not start.";
    }

    channel_->SetMethodCallHandler(
        [this](const MethodCall<EncodableValue>& call,
               std::unique_ptr<MethodResult<EncodableValue>> result) {
          HandleMethodCall(call, std::move(result));
        });
  }

  ~Impl() {
    StopDesktopServer(false);
    if (winsock_ready_) {
      WSACleanup();
    }
  }

 private:
  void HandleMethodCall(
      const MethodCall<EncodableValue>& call,
      std::unique_ptr<MethodResult<EncodableValue>> result) {
    const auto& method = call.method_name();

    if (method == "getState") {
      result->Success(BuildState());
      return;
    }

    if (method == "takeReceivedBarcodes") {
      result->Success(TakeReceivedBarcodes());
      return;
    }

    if (method == "startDesktopServer") {
      if (StartDesktopServer()) {
        result->Success(BuildState());
      } else {
        result->Error("server_start_failed", last_error_, BuildState());
      }
      return;
    }

    if (method == "stopDesktopServer") {
      StopDesktopServer(true);
      result->Success(BuildState());
      return;
    }

    if (method == "disconnect") {
      DisconnectClient(true);
      result->Success(BuildState());
      return;
    }

    if (method == "getPairedDevices") {
      result->Success(EncodableList());
      return;
    }

    if (method == "connectToDevice" || method == "sendBarcode") {
      result->Error(
          "unsupported_on_windows",
          "The Windows app hosts the Bluetooth barcode receiver. Connect from the Android app instead.",
          BuildState());
      return;
    }

    result->NotImplemented();
  }

  bool StartDesktopServer() {
    std::lock_guard<std::mutex> lock(mutex_);
    if (server_running_) {
      return true;
    }
    if (!winsock_ready_) {
      last_error_ = "Windows Bluetooth networking is not ready on this PC.";
      return false;
    }

    SOCKET server_socket = socket(AF_BTH, SOCK_STREAM, BTHPROTO_RFCOMM);
    if (server_socket == INVALID_SOCKET) {
      const int error = WSAGetLastError();
      last_error_ = IsBluetoothLikelyOffError(error)
                        ? BuildBluetoothOffMessage(
                              "start the Bluetooth receiver", error)
                        : BuildSocketErrorMessage(
                              "The Bluetooth receiver socket could not be created",
                              error);
      return false;
    }

    SOCKADDR_BTH socket_address{};
    socket_address.addressFamily = AF_BTH;
    socket_address.btAddr = 0;
    socket_address.serviceClassId = kServiceGuid;
    socket_address.port = BT_PORT_ANY;

    if (bind(server_socket, reinterpret_cast<SOCKADDR*>(&socket_address),
             sizeof(socket_address)) == SOCKET_ERROR) {
      const int error = WSAGetLastError();
      last_error_ = IsBluetoothLikelyOffError(error)
                        ? BuildBluetoothOffMessage(
                              "start the Bluetooth receiver", error)
                        : BuildSocketErrorMessage(
                              "The Bluetooth receiver could not bind", error);
      closesocket(server_socket);
      return false;
    }

    int address_length = sizeof(socket_address);
    if (getsockname(server_socket, reinterpret_cast<SOCKADDR*>(&socket_address),
                    &address_length) == SOCKET_ERROR) {
      const int error = WSAGetLastError();
      last_error_ = IsBluetoothLikelyOffError(error)
                        ? BuildBluetoothOffMessage(
                              "start the Bluetooth receiver", error)
                        : BuildSocketErrorMessage(
                              "The Bluetooth receiver could not read its local address",
                              error);
      closesocket(server_socket);
      return false;
    }

    if (listen(server_socket, 1) == SOCKET_ERROR) {
      const int error = WSAGetLastError();
      last_error_ = IsBluetoothLikelyOffError(error)
                        ? BuildBluetoothOffMessage(
                              "start the Bluetooth receiver", error)
                        : BuildSocketErrorMessage(
                              "The Bluetooth receiver could not listen", error);
      closesocket(server_socket);
      return false;
    }

    if (!RegisterService(socket_address)) {
      closesocket(server_socket);
      return false;
    }

    server_socket_ = server_socket;
    server_running_ = true;
    stop_requested_ = false;
    local_device_address_ = FormatBluetoothAddress(socket_address.btAddr);
    rfcomm_port_ = static_cast<int>(socket_address.port);
    last_error_.clear();

    accept_thread_ = std::thread([this]() { AcceptLoop(); });
    return true;
  }

  bool RegisterService(const SOCKADDR_BTH& address) {
    SOCKADDR_BTH local_copy = address;
    CSADDR_INFO socket_info{};
    socket_info.LocalAddr.iSockaddrLength = sizeof(local_copy);
    socket_info.LocalAddr.lpSockaddr = reinterpret_cast<LPSOCKADDR>(&local_copy);
    socket_info.iSocketType = SOCK_STREAM;
    socket_info.iProtocol = BTHPROTO_RFCOMM;

    GUID service_guid = kServiceGuid;
    WSAQUERYSET query{};
    query.dwSize = sizeof(query);
    query.lpszServiceInstanceName = const_cast<LPWSTR>(kServiceName);
    query.lpServiceClassId = &service_guid;
    query.dwNameSpace = NS_BTH;
    query.dwNumberOfCsAddrs = 1;
    query.lpcsaBuffer = &socket_info;

    if (WSASetService(&query, RNRSERVICE_REGISTER, 0) == SOCKET_ERROR) {
      last_error_ =
          BuildSocketErrorMessage("The Bluetooth service could not be advertised",
                                  WSAGetLastError());
      return false;
    }

    return true;
  }

  void StopDesktopServer(bool clear_error) {
    std::thread accept_thread;
    {
      std::lock_guard<std::mutex> lock(mutex_);
      stop_requested_ = true;
      server_running_ = false;
      if (server_socket_ != INVALID_SOCKET) {
        shutdown(server_socket_, SD_BOTH);
        closesocket(server_socket_);
        server_socket_ = INVALID_SOCKET;
      }
      if (clear_error) {
        last_error_.clear();
      }
      if (accept_thread_.joinable()) {
        accept_thread = std::move(accept_thread_);
      }
      local_device_address_.clear();
      rfcomm_port_ = -1;
    }

    DisconnectClient(clear_error);

    if (accept_thread.joinable()) {
      accept_thread.join();
    }
  }

  void DisconnectClient(bool clear_error) {
    std::thread client_thread;
    {
      std::lock_guard<std::mutex> lock(mutex_);
      if (client_socket_ != INVALID_SOCKET) {
        shutdown(client_socket_, SD_BOTH);
        closesocket(client_socket_);
        client_socket_ = INVALID_SOCKET;
      }
      connection_address_.clear();
      connection_name_.clear();
      if (clear_error) {
        last_error_.clear();
      }
      if (client_thread_.joinable()) {
        client_thread = std::move(client_thread_);
      }
    }

    if (client_thread.joinable() &&
        client_thread.get_id() != std::this_thread::get_id()) {
      client_thread.join();
    }
  }

  void AcceptLoop() {
    while (true) {
      SOCKET accepted_socket = INVALID_SOCKET;
      SOCKET listening_socket = INVALID_SOCKET;
      SOCKADDR_BTH remote_address{};
      int remote_length = sizeof(remote_address);

      {
        std::lock_guard<std::mutex> lock(mutex_);
        if (stop_requested_ || server_socket_ == INVALID_SOCKET) {
          break;
        }
        listening_socket = server_socket_;
      }

      accepted_socket = accept(listening_socket,
                               reinterpret_cast<SOCKADDR*>(&remote_address),
                               &remote_length);

      if (accepted_socket == INVALID_SOCKET) {
        const int error = WSAGetLastError();
        std::lock_guard<std::mutex> lock(mutex_);
        if (!stop_requested_) {
          last_error_ = BuildSocketErrorMessage(
              "The Bluetooth receiver stopped accepting connections", error);
        }
        break;
      }

      DisconnectClient(true);

      {
        std::lock_guard<std::mutex> lock(mutex_);
        client_socket_ = accepted_socket;
        connection_address_ = FormatBluetoothAddress(remote_address.btAddr);
        connection_name_ = connection_address_;
        last_error_.clear();
      }

      client_thread_ = std::thread(
          [this, accepted_socket]() { ReceiveBarcodes(accepted_socket); });
    }
  }

  void ReceiveBarcodes(SOCKET socket) {
    std::string buffer;
    char chunk[512];

    while (true) {
      const int received = recv(socket, chunk, sizeof(chunk), 0);
      if (received > 0) {
        buffer.append(chunk, received);
        std::size_t newline_index = 0;
        while ((newline_index = buffer.find('\n')) != std::string::npos) {
          std::string line = buffer.substr(0, newline_index);
          buffer.erase(0, newline_index + 1);
          TrimLine(&line);
          if (!line.empty()) {
            std::lock_guard<std::mutex> lock(mutex_);
            pending_barcodes_.push_back(line);
            last_error_.clear();
          }
        }
        continue;
      }

      if (received == 0) {
        break;
      }

      const int error = WSAGetLastError();
      std::lock_guard<std::mutex> lock(mutex_);
      if (!stop_requested_) {
        last_error_ = BuildSocketErrorMessage(
            "The phone connection to the PC was interrupted", error);
      }
      break;
    }

    std::lock_guard<std::mutex> lock(mutex_);
    if (client_socket_ == socket) {
      closesocket(client_socket_);
      client_socket_ = INVALID_SOCKET;
      connection_address_.clear();
      connection_name_.clear();
    }
  }

  EncodableValue BuildState() {
    std::lock_guard<std::mutex> lock(mutex_);

    EncodableMap state;
    state[EncodableValue("isSupported")] = EncodableValue(true);
    state[EncodableValue("platform")] = EncodableValue("windows");
    state[EncodableValue("isBluetoothAvailable")] = EncodableValue(winsock_ready_);
    state[EncodableValue("isBluetoothEnabled")] = EncodableValue(winsock_ready_);
    state[EncodableValue("isServerRunning")] = EncodableValue(server_running_);
    state[EncodableValue("isConnected")] =
        EncodableValue(client_socket_ != INVALID_SOCKET);
    state[EncodableValue("isDiscovering")] = EncodableValue(false);
    state[EncodableValue("connectionName")] =
        connection_name_.empty() ? EncodableValue() : EncodableValue(connection_name_);
    state[EncodableValue("connectionAddress")] = connection_address_.empty()
                                                     ? EncodableValue()
                                                     : EncodableValue(connection_address_);
    state[EncodableValue("localDeviceName")] =
        EncodableValue(NarrowFromWide(local_device_name_));
    state[EncodableValue("localDeviceAddress")] = local_device_address_.empty()
                                                      ? EncodableValue()
                                                      : EncodableValue(local_device_address_);
    state[EncodableValue("serviceUuid")] = EncodableValue(kServiceUuidString);
    state[EncodableValue("lastError")] =
        last_error_.empty() ? EncodableValue() : EncodableValue(last_error_);
    state[EncodableValue("statusMessage")] =
        EncodableValue(BuildStatusMessageLocked());
    return EncodableValue(state);
  }

  std::string BuildStatusMessageLocked() const {
    if (!winsock_ready_) {
      return "Windows Bluetooth networking is not available on this PC.";
    }
    if (client_socket_ != INVALID_SOCKET) {
      return "Phone connected. Scan on mobile and the barcode will be delivered to this PC.";
    }
    if (server_running_) {
      return "PC receiver is ready. Pair the phone with this PC in Bluetooth settings, then connect from the mobile Barcode tab.";
    }
    return "Start the desktop Bluetooth receiver so the phone can connect and send scanned barcodes.";
  }

  EncodableValue TakeReceivedBarcodes() {
    std::lock_guard<std::mutex> lock(mutex_);
    EncodableList barcodes;
    for (const auto& barcode : pending_barcodes_) {
      barcodes.emplace_back(barcode);
    }
    pending_barcodes_.clear();
    return EncodableValue(barcodes);
  }

  HWND window_;
  bool winsock_ready_ = false;
  std::wstring local_device_name_;
  std::string local_device_address_;
  std::string connection_address_;
  std::string connection_name_;
  std::string last_error_;
  int rfcomm_port_ = -1;
  SOCKET server_socket_ = INVALID_SOCKET;
  SOCKET client_socket_ = INVALID_SOCKET;
  bool server_running_ = false;
  bool stop_requested_ = false;
  std::vector<std::string> pending_barcodes_;
  std::thread accept_thread_;
  std::thread client_thread_;
  std::mutex mutex_;
  std::unique_ptr<MethodChannel<EncodableValue>> channel_;
};

BluetoothBarcodeBridge::BluetoothBarcodeBridge(flutter::BinaryMessenger* messenger,
                                               HWND window)
    : impl_(std::make_unique<Impl>(messenger, window)) {}

BluetoothBarcodeBridge::~BluetoothBarcodeBridge() = default;
