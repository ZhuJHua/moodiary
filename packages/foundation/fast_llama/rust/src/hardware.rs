use llama_cpp_2::{LlamaBackendDevice, LlamaBackendDeviceType};

use crate::api::llama::HardwareInfo;

#[derive(Debug, PartialEq)]
pub struct Hardware {
    pub gpu_index: usize,
    pub info: HardwareInfo,
}

fn pick(devices: &[LlamaBackendDevice]) -> Option<Hardware> {
    let largest = |kind: LlamaBackendDeviceType| {
        devices
            .iter()
            .filter(|d| {
                d.backend.eq_ignore_ascii_case("Vulkan")
                    && d.device_type == kind
                    && d.memory_total > 0
            })
            .max_by_key(|d| d.memory_total)
    };
    let gpu = largest(LlamaBackendDeviceType::Gpu)
        .or_else(|| largest(LlamaBackendDeviceType::IntegratedGpu))?;
    // The CPU device reports the physical memory.
    let cpu = devices
        .iter()
        .find(|d| d.device_type == LlamaBackendDeviceType::Cpu)?;
    Some(Hardware {
        gpu_index: gpu.index,
        info: HardwareInfo {
            ram_bytes: cpu.memory_total as i64,
            vram_bytes: gpu.memory_total as i64,
            unified: gpu.device_type == LlamaBackendDeviceType::IntegratedGpu,
        },
    })
}

/// What the `/arch:AVX2` build of ggml executes unconditionally.
#[cfg(target_os = "windows")]
fn cpu_supported() -> bool {
    std::arch::is_x86_feature_detected!("avx2")
        && std::arch::is_x86_feature_detected!("fma")
        && std::arch::is_x86_feature_detected!("f16c")
}

/// `vulkan-1.dll` is delay-loaded, so calling into it when it is missing would crash.
#[cfg(target_os = "windows")]
fn has_vulkan_loader() -> bool {
    use std::ffi::{c_char, c_void};

    unsafe extern "system" {
        fn LoadLibraryA(name: *const c_char) -> *mut c_void;
    }
    !unsafe { LoadLibraryA(c"vulkan-1.dll".as_ptr()) }.is_null()
}

#[cfg(target_os = "windows")]
pub fn detect() -> Option<&'static Hardware> {
    use std::sync::LazyLock;

    static HARDWARE: LazyLock<Option<Hardware>> = LazyLock::new(|| {
        if !cpu_supported() || !has_vulkan_loader() {
            return None;
        }
        pick(&llama_cpp_2::list_llama_ggml_backend_devices(
            &crate::session::BACKEND,
        ))
    });
    HARDWARE.as_ref()
}

#[cfg(test)]
mod tests {
    use super::*;

    fn device(
        index: usize,
        backend: &str,
        device_type: LlamaBackendDeviceType,
        gb: usize,
    ) -> LlamaBackendDevice {
        LlamaBackendDevice {
            index,
            name: String::new(),
            description: String::new(),
            backend: backend.into(),
            memory_total: gb << 30,
            memory_free: gb << 30,
            device_type,
        }
    }

    #[test]
    fn picks_largest_discrete_vulkan_gpu_over_larger_integrated_gpu() {
        let picked = pick(&[
            device(0, "Vulkan", LlamaBackendDeviceType::IntegratedGpu, 32),
            device(1, "Vulkan", LlamaBackendDeviceType::Gpu, 8),
            device(2, "Vulkan", LlamaBackendDeviceType::Gpu, 16),
            device(3, "CPU", LlamaBackendDeviceType::Cpu, 64),
        ]);
        assert_eq!(
            picked,
            Some(Hardware {
                gpu_index: 2,
                info: HardwareInfo {
                    ram_bytes: 64 << 30,
                    vram_bytes: 16 << 30,
                    unified: false,
                },
            })
        );
    }

    #[test]
    fn falls_back_to_integrated_vulkan_gpu_when_no_discrete_exists() {
        let picked = pick(&[
            device(0, "Vulkan", LlamaBackendDeviceType::IntegratedGpu, 24),
            device(1, "CPU", LlamaBackendDeviceType::Cpu, 64),
        ]);
        assert_eq!(
            picked,
            Some(Hardware {
                gpu_index: 0,
                info: HardwareInfo {
                    ram_bytes: 64 << 30,
                    vram_bytes: 24 << 30,
                    unified: true,
                },
            })
        );
    }

    #[test]
    fn ignores_non_vulkan_and_zero_memory_devices() {
        assert_eq!(
            pick(&[
                device(0, "Vulkan", LlamaBackendDeviceType::Gpu, 0),
                device(1, "CUDA", LlamaBackendDeviceType::Gpu, 24),
                device(2, "CPU", LlamaBackendDeviceType::Cpu, 32),
            ]),
            None
        );
    }
}
