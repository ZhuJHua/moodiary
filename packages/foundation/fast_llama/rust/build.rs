use std::env;
use std::process::Command;

fn main() {
    println!("cargo:rerun-if-changed=build.rs");
    match env::var("CARGO_CFG_TARGET_OS").as_deref() {
        // rustc links no compiler-rt, which the `@available` checks in llama.cpp's Metal backend need.
        Ok("macos") => {
            let output = Command::new("xcrun")
                .args(["clang", "--print-runtime-dir"])
                .output()
                .expect("xcrun starts");
            let runtime = String::from_utf8(output.stdout).expect("the path is UTF-8");
            println!("cargo:rustc-link-arg={}/libclang_rt.osx.a", runtime.trim());
        }
        // Delay-load vulkan-1.dll so fastllama.dll still loads cleanly on Windows systems without a Vulkan driver.
        Ok("windows") if env::var("CARGO_CFG_TARGET_ENV").as_deref() == Ok("msvc") => {
            println!("cargo:rustc-link-lib=delayimp");
            println!("cargo:rustc-link-arg=/DELAYLOAD:vulkan-1.dll");
        }
        _ => {}
    }
}
