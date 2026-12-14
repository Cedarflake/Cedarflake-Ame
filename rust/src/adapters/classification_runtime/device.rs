use windows::Win32::Graphics::Direct3D::D3D_FEATURE_LEVEL_11_0;
use windows::Win32::Graphics::Direct3D12::{D3D12CreateDevice, ID3D12Device};
use windows::Win32::Graphics::Dxgi::{
    CreateDXGIFactory1, DXGI_ADAPTER_DESC1, DXGI_ADAPTER_FLAG_SOFTWARE, IDXGIFactory1,
};

pub(super) struct GpuDevice {
    pub index: i32,
    pub name: String,
    memory: usize,
}

fn hardware_candidate(index: u32, description: &DXGI_ADAPTER_DESC1) -> Option<GpuDevice> {
    if description.Flags & DXGI_ADAPTER_FLAG_SOFTWARE.0 as u32 != 0 {
        return None;
    }
    // A primary WARP display can expose D3D12 without the DXGI software flag.
    if (description.VendorId, description.DeviceId) == (0x1414, 0x008c) {
        return None;
    }
    let length = description
        .Description
        .iter()
        .position(|value| *value == 0)
        .unwrap_or(description.Description.len());
    let name = String::from_utf16_lossy(&description.Description[..length]);
    if name
        .trim()
        .eq_ignore_ascii_case("Microsoft Basic Render Driver")
        || name
            .trim()
            .eq_ignore_ascii_case("Microsoft Basic Display Adapter")
    {
        return None;
    }
    Some(GpuDevice {
        index: index as i32,
        name,
        memory: description.DedicatedVideoMemory,
    })
}

pub(super) fn preferred_gpu() -> Option<GpuDevice> {
    // COM interfaces own their references; no pointer or device outlives this probe.
    let factory: IDXGIFactory1 = unsafe { CreateDXGIFactory1() }.ok()?;
    let mut preferred: Option<GpuDevice> = None;
    for index in 0..32 {
        let Ok(adapter) = (unsafe { factory.EnumAdapters1(index) }) else {
            break;
        };
        let Ok(description) = (unsafe { adapter.GetDesc1() }) else {
            continue;
        };
        let Some(candidate) = hardware_candidate(index, &description) else {
            continue;
        };
        if preferred
            .as_ref()
            .is_some_and(|chosen| chosen.memory >= candidate.memory)
        {
            continue;
        }
        let mut device: Option<ID3D12Device> = None;
        if unsafe { D3D12CreateDevice(&adapter, D3D_FEATURE_LEVEL_11_0, &mut device) }.is_err() {
            continue;
        }
        drop(device);
        preferred = Some(candidate);
    }
    preferred
}

#[cfg(test)]
mod tests {
    use super::*;

    fn adapter(name: &str) -> DXGI_ADAPTER_DESC1 {
        let mut desc = DXGI_ADAPTER_DESC1::default();
        for (slot, unit) in desc.Description.iter_mut().zip(name.encode_utf16()) {
            *slot = unit;
        }
        desc
    }

    #[test]
    fn software_only_displays_leave_no_directml_candidate() {
        let flagged = DXGI_ADAPTER_DESC1 {
            Flags: DXGI_ADAPTER_FLAG_SOFTWARE.0 as u32,
            ..adapter("Software renderer")
        };
        let warp = DXGI_ADAPTER_DESC1 {
            VendorId: 0x1414,
            DeviceId: 0x008c,
            ..adapter("Localized renderer")
        };
        for desc in [
            flagged,
            warp,
            adapter("Microsoft Basic Render Driver"),
            adapter("Microsoft Basic Display Adapter"),
        ] {
            assert!(hardware_candidate(0, &desc).is_none());
        }
    }

    #[test]
    fn shared_memory_gpu_keeps_its_original_index_after_a_basic_display() {
        let adapters = [
            adapter("Microsoft Basic Render Driver"),
            adapter("Intel(R) Iris(R) Xe Graphics"),
        ];
        let gpu = adapters
            .iter()
            .enumerate()
            .find_map(|(index, desc)| hardware_candidate(index as u32, desc))
            .unwrap();
        assert_eq!(gpu.index, 1);
        assert_eq!(gpu.memory, 0);
    }
}
