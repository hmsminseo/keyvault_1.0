//! Keyvault core. Screens live in Dart; everything that handles secrets lives here.
//!
//! The product name is not defined in Rust. The single UI constant is `kAppName`
//! in the Flutter app.

pub mod api;
mod core;
pub mod desktop_bridge;

#[cfg(feature = "fuzzing")]
pub mod fuzz_entry;

#[allow(clippy::all, unused, non_snake_case, non_camel_case_types)]
mod frb_generated; // AUTO INJECTED BY flutter_rust_bridge. This line may not be accurate, and you can change it according to your needs.
