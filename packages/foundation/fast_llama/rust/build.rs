use std::env;
use std::process::Command;

// rustc links no compiler-rt, which the `@available` checks in llama.cpp's Metal backend need.
fn main() {
    println!("cargo:rerun-if-changed=build.rs");
    if env::var("CARGO_CFG_TARGET_OS").as_deref() != Ok("macos") {
        return;
    }
    let output = Command::new("xcrun")
        .args(["clang", "--print-runtime-dir"])
        .output()
        .expect("xcrun starts");
    let runtime = String::from_utf8(output.stdout).expect("the path is UTF-8");
    println!("cargo:rustc-link-arg={}/libclang_rt.osx.a", runtime.trim());
}
