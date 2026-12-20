#![no_main]

libfuzzer_sys::fuzz_target!(|data: &[u8]| {
    rust_lib_keyvault::fuzz_entry::import_export(data);
});
