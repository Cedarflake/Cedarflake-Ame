use windows::Win32::Devices::Display::{
    DISPLAYCONFIG_ADAPTER_NAME, DISPLAYCONFIG_DEVICE_INFO_GET_ADAPTER_NAME,
    DISPLAYCONFIG_DEVICE_INFO_HEADER, DisplayConfigGetDeviceInfo,
};
use windows::Win32::Graphics::Direct3D::D3D_FEATURE_LEVEL_11_0;
use windows::Win32::Graphics::Direct3D12::{D3D12CreateDevice, ID3D12Device};
use windows::Win32::Graphics::Dxgi::{
    CreateDXGIFactory1, DXGI_ADAPTER_DESC1, DXGI_ADAPTER_FLAG_SOFTWARE, IDXGIFactory1,
};

pub(super) struct GpuDevice {
    pub id: String,
    pub index: i32,
    pub name: String,
    memory: usize,
    hardware: [u32; 4],
    has_device_path: bool,
}

fn adapter_path(desc: &DXGI_ADAPTER_DESC1) -> String {
    let mut packet = DISPLAYCONFIG_ADAPTER_NAME {
        header: DISPLAYCONFIG_DEVICE_INFO_HEADER {
            r#type: DISPLAYCONFIG_DEVICE_INFO_GET_ADAPTER_NAME,
            size: size_of::<DISPLAYCONFIG_ADAPTER_NAME>() as u32,
            adapterId: desc.AdapterLuid,
            id: 0,
        },
        ..Default::default()
    };
    // SAFETY: ADR 0039. The header is the first field of the complete, writable packet.
    // The synchronous call retains no pointer and the returned path stays inside the adapter.
    if unsafe { DisplayConfigGetDeviceInfo((&raw mut packet).cast()) } == 0 {
        let end = packet
            .adapterDevicePath
            .iter()
            .position(|&u| u == 0)
            .unwrap_or(0);
        String::from_utf16_lossy(&packet.adapterDevicePath[..end]).to_lowercase()
    } else {
        String::new()
    }
}

fn hardware_candidate(
    index: u32,
    description: &DXGI_ADAPTER_DESC1,
    path: &str,
) -> Option<GpuDevice> {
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
    // ROOT display endpoints can mirror a physical adapter under separate LUIDs.
    let path = if path.starts_with(r"\\?\root#display#") {
        ""
    } else {
        path
    };
    let hardware = [
        description.VendorId,
        description.DeviceId,
        description.SubSysId,
        description.Revision,
    ];
    let key = format!("{hardware:?}:{path}");
    Some(GpuDevice {
        id: blake3::hash(key.as_bytes()).to_hex().to_string(),
        index: index as i32,
        name,
        memory: description.DedicatedVideoMemory,
        hardware,
        has_device_path: !path.is_empty(),
    })
}

pub(super) fn candidates() -> Vec<GpuDevice> {
    // SAFETY: ADR 0039. Each COM interface owns its reference through the synchronous calls.
    let Ok(factory) = (unsafe { CreateDXGIFactory1::<IDXGIFactory1>() }) else {
        return Vec::new();
    };
    let mut devices: Vec<GpuDevice> = Vec::new();
    for index in 0..32 {
        let Ok(adapter) = (unsafe { factory.EnumAdapters1(index) }) else {
            break;
        };
        let Ok(description) = (unsafe { adapter.GetDesc1() }) else {
            continue;
        };
        let Some(candidate) = hardware_candidate(index, &description, &adapter_path(&description))
        else {
            continue;
        };
        if devices.iter().any(|gpu| gpu.id == candidate.id) {
            continue;
        }
        // SAFETY: A null output asks for a capability check only. S_FALSE is success.
        let supported = unsafe {
            D3D12CreateDevice::<_, ID3D12Device>(
                &adapter,
                D3D_FEATURE_LEVEL_11_0,
                std::ptr::null_mut(),
            )
        };
        if supported.is_ok() {
            devices.push(candidate);
        }
    }
    omit_display_aliases(&mut devices);
    devices.sort_by_key(|device| std::cmp::Reverse(device.memory));
    distinguish_names(&mut devices);
    devices
}

fn omit_display_aliases(devices: &mut Vec<GpuDevice>) {
    let identified: Vec<_> = devices
        .iter()
        .filter(|gpu| gpu.has_device_path)
        .map(|gpu| gpu.hardware)
        .collect();
    devices.retain(|gpu| gpu.has_device_path || !identified.contains(&gpu.hardware));
}

fn distinguish_names(devices: &mut [GpuDevice]) {
    let mut counts = std::collections::HashMap::new();
    for device in devices.iter() {
        *counts.entry(device.name.clone()).or_insert(0) += 1;
    }
    for device in devices.iter_mut().rev() {
        if let Some(number) = counts.get_mut(&device.name) {
            if *number > 1 {
                device.name = format!("{} ({number})", device.name);
            }
            *number -= 1;
        }
    }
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
            assert!(hardware_candidate(0, &desc, "").is_none());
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
            .find_map(|(index, desc)| hardware_candidate(index as u32, desc, ""))
            .unwrap();
        assert_eq!(gpu.index, 1);
        assert_eq!(gpu.memory, 0);
    }

    #[test]
    fn display_aliases_collapse_without_losing_same_model_physical_cards() {
        let desc = adapter("GPU");
        let mut cards = vec![
            hardware_candidate(0, &desc, r"\\?\root#display#0000").unwrap(),
            hardware_candidate(1, &desc, r"\\?\pci#card#a").unwrap(),
            hardware_candidate(2, &desc, r"\\?\pci#card#b").unwrap(),
        ];
        omit_display_aliases(&mut cards);
        assert_eq!(
            cards.iter().map(|card| card.index).collect::<Vec<_>>(),
            [1, 2]
        );
        assert_ne!(cards[0].id, cards[1].id);
        assert_eq!(
            cards[0].id,
            hardware_candidate(4, &desc, r"\\?\pci#card#a").unwrap().id
        );
        distinguish_names(&mut cards);
        assert_ne!(cards[0].name, cards[1].name);
    }
}
