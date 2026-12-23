//! Chrome, Edge, Brave, Chromium, and Firefox native messaging host.
//! Framing is a 4-byte little-endian length plus UTF-8 JSON on stdin/stdout.

fn main() {
    rust_lib_keyvault::desktop_bridge::run_native_host();
}
