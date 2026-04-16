#ifndef RUNNER_BLUETOOTH_BARCODE_BRIDGE_H_
#define RUNNER_BLUETOOTH_BARCODE_BRIDGE_H_

#include <flutter/binary_messenger.h>
#include <windows.h>

#include <memory>

class BluetoothBarcodeBridge {
 public:
  BluetoothBarcodeBridge(flutter::BinaryMessenger* messenger, HWND window);
  ~BluetoothBarcodeBridge();

 private:
  class Impl;
  std::unique_ptr<Impl> impl_;
};

#endif  // RUNNER_BLUETOOTH_BARCODE_BRIDGE_H_
