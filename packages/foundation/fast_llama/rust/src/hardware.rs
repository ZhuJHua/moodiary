#[cfg(any(target_os = "windows", test))]
use llama_cpp_2::{LlamaBackendDevice, LlamaBackendDeviceType};

#[cfg(any(target_os = "windows", test))]
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct SelectedGpu {
    pub index: usize,
    pub vram_bytes: u64,
    pub unified: bool,
}

#[cfg(any(target_os = "windows", test))]
fn pick_vulkan_gpu(devices: &[LlamaBackendDevice]) -> Option<SelectedGpu> {
    let best = |kind: LlamaBackendDeviceType| {
        devices
            .iter()
            .filter(|d| {
                d.backend.eq_ignore_ascii_case("Vulkan")
                    && d.device_type == kind
                    && d.memory_total > 0
            })
            .max_by_key(|d| d.memory_total)
            .map(|d| SelectedGpu {
                index: d.index,
                vram_bytes: d.memory_total as u64,
                unified: kind == LlamaBackendDeviceType::IntegratedGpu,
            })
    };
    best(LlamaBackendDeviceType::Gpu).or_else(|| best(LlamaBackendDeviceType::IntegratedGpu))
}

#[cfg(target_os = "windows")]
mod imp {
    use std::ffi::{c_char, c_void};
    use std::sync::OnceLock;

    use llama_cpp_2::list_llama_ggml_backend_devices;

    use super::{SelectedGpu, pick_vulkan_gpu};
    use crate::api::llama::HardwareInfo;
    use crate::session;

    fn cpu_supported() -> bool {
        #[cfg(any(target_arch = "x86", target_arch = "x86_64"))]
        {
            std::arch::is_x86_feature_detected!("avx2")
                && std::arch::is_x86_feature_detected!("fma")
                && std::arch::is_x86_feature_detected!("f16c")
        }
        #[cfg(not(any(target_arch = "x86", target_arch = "x86_64")))]
        {
            false
        }
    }

    fn has_vulkan_loader() -> bool {
        unsafe extern "system" {
            fn LoadLibraryA(name: *const c_char) -> *mut c_void;
            fn FreeLibrary(module: *mut c_void) -> i32;
        }
        let handle = unsafe { LoadLibraryA(c"vulkan-1.dll".as_ptr()) };
        if handle.is_null() {
            return false;
        }
        unsafe { FreeLibrary(handle) };
        true
    }

    fn total_physical_memory() -> Option<u64> {
        #[repr(C)]
        #[derive(Default)]
        struct MemoryStatusEx {
            length: u32,
            memory_load: u32,
            total_phys: u64,
            avail_phys: u64,
            total_page_file: u64,
            avail_page_file: u64,
            total_virtual: u64,
            avail_virtual: u64,
            avail_extended_virtual: u64,
        }
        unsafe extern "system" {
            fn GlobalMemoryStatusEx(buffer: *mut MemoryStatusEx) -> i32;
        }
        let mut status = MemoryStatusEx {
            length: size_of::<MemoryStatusEx>() as u32,
            ..Default::default()
        };
        let ok = unsafe { GlobalMemoryStatusEx(&raw mut status) };
        (ok != 0 && status.total_phys > 0).then_some(status.total_phys)
    }

    pub fn physical_core_count() -> Option<i32> {
        const RELATION_PROCESSOR_CORE: u32 = 0;
        unsafe extern "system" {
            fn GetLogicalProcessorInformationEx(
                relationship: u32,
                buffer: *mut u8,
                returned_length: *mut u32,
            ) -> i32;
        }
        let mut len = 0_u32;
        unsafe {
            GetLogicalProcessorInformationEx(
                RELATION_PROCESSOR_CORE,
                std::ptr::null_mut(),
                &raw mut len,
            );
        }
        if len == 0 {
            return None;
        }
        let mut buffer = vec![0_u8; len as usize];
        let ok = unsafe {
            GetLogicalProcessorInformationEx(
                RELATION_PROCESSOR_CORE,
                buffer.as_mut_ptr(),
                &raw mut len,
            )
        };
        if ok == 0 {
            return None;
        }
        let mut offset = 0_usize;
        let mut cores = 0_i32;
        let total = (len as usize).min(buffer.len());
        while offset + 8 <= total {
            let relationship = u32::from_ne_bytes(buffer[offset..offset + 4].try_into().ok()?);
            let entry_size =
                u32::from_ne_bytes(buffer[offset + 4..offset + 8].try_into().ok()?) as usize;
            if entry_size < 8 || entry_size > total - offset {
                break;
            }
            if relationship == RELATION_PROCESSOR_CORE {
                cores += 1;
            }
            offset += entry_size;
        }
        (cores > 0).then_some(cores)
    }

    pub fn selected_gpu() -> Option<&'static SelectedGpu> {
        static GPU: OnceLock<Option<SelectedGpu>> = OnceLock::new();
        GPU.get_or_init(|| {
            if !cpu_supported() || !has_vulkan_loader() {
                return None;
            }
            pick_vulkan_gpu(&list_llama_ggml_backend_devices(session::backend()))
        })
        .as_ref()
    }

    pub fn probe() -> Option<HardwareInfo> {
        let gpu = selected_gpu()?;
        let ram_bytes = total_physical_memory()?;
        Some(HardwareInfo {
            ram_bytes,
            vram_bytes: gpu.vram_bytes,
            unified: gpu.unified,
        })
    }
}

#[cfg(target_os = "windows")]
pub use imp::{physical_core_count, probe, selected_gpu};

#[cfg(not(target_os = "windows"))]
pub fn probe() -> Option<crate::api::llama::HardwareInfo> {
    None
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
        let picked = pick_vulkan_gpu(&[
            device(0, "CPU", LlamaBackendDeviceType::Cpu, 64),
            device(1, "Vulkan", LlamaBackendDeviceType::IntegratedGpu, 32),
            device(2, "Vulkan", LlamaBackendDeviceType::Gpu, 8),
            device(3, "Vulkan", LlamaBackendDeviceType::Gpu, 16),
        ]);
        assert_eq!(
            picked,
            Some(SelectedGpu {
                index: 3,
                vram_bytes: 16 << 30,
                unified: false,
            })
        );
    }

    #[test]
    fn falls_back_to_integrated_vulkan_gpu_when_no_discrete_exists() {
        let picked = pick_vulkan_gpu(&[
            device(0, "CPU", LlamaBackendDeviceType::Cpu, 64),
            device(1, "Vulkan", LlamaBackendDeviceType::IntegratedGpu, 24),
        ]);
        assert_eq!(
            picked,
            Some(SelectedGpu {
                index: 1,
                vram_bytes: 24 << 30,
                unified: true,
            })
        );
    }

    #[test]
    fn ignores_non_vulkan_and_zero_memory_devices() {
        assert_eq!(
            pick_vulkan_gpu(&[
                device(0, "CPU", LlamaBackendDeviceType::Cpu, 32),
                device(1, "Vulkan", LlamaBackendDeviceType::Gpu, 0),
                device(2, "CUDA", LlamaBackendDeviceType::Gpu, 24),
            ]),
            None
        );
    }
}
