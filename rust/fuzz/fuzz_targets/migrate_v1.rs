#![no_main]

libfuzzer_sys::fuzz_target!(|data: &[u8]| {
    rust_lib_keyvault::fuzz_entry::migrate_v1(data);
});
