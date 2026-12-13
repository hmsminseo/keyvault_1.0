#![no_main]

libfuzzer_sys::fuzz_target!(|data: &[u8]| {
    rust_lib_keyvault::fuzz_entry::open_share(data);
});
