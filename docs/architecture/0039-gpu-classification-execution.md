# ADR 0039: Default-enabled GPU image classification

Status: Accepted

Date: 2026-11-07

## Context and decision

The SigLIP 2 image encoder serves smart albums, semantic indexing and image search. One saved
`分析设备` preference selects automatic placement (default), a specific local GPU or CPU.
Text encoding retains the CPU path.

Use ONNX Runtime DirectML 1.24.4 with DirectML 1.15.4 in the existing isolated worker. The CPU
runtime remains ONNX Runtime 1.31.1. The pinned `ort` 2.0.0-rc.15 binding uses API 24, supported by
both runtime versions. Runtime selection is immutable within one worker process.

DXGI enumeration excludes software adapters, including the Microsoft basic renderer when a
[primary display omits the software flag](https://learn.microsoft.com/en-us/windows/win32/direct3ddxgi/d3d10-graphics-programming-guide-dxgi#new-info-about-enumerating-adapters-for-windows-8).
Hardware with shared memory remains eligible. Automatic placement tries D3D12 adapters in descending
order of dedicated memory, retaining enumeration order on ties. DirectML receives the original DXGI
index. A manual preference admits just the matching adapter. Missing GPU payloads or an exhausted
candidate list select CPU without changing that preference.

GPU startup or inference failures exclude the adapter for the rest of this process. The runtime
joins foreground work, retires the old scheduler and rechecks session and run ownership before
choosing again. A still-current image search keeps its reply channel across the change. Cancellation,
source errors and rejected model artifacts retain their own handling. A CPU failure terminates
device selection. Restarting Ame allows a recovered adapter to be considered again.

The adapter's `device.rs` owns the narrow unsafe Windows API calls. `CreateDXGIFactory1` returns an
owned COM interface. Enumeration returns owned adapter references and `GetDesc1` supplies a copied
description. The desktop calls [`D3D12CreateDevice`](https://learn.microsoft.com/windows/win32/api/d3d12/nf-d3d12-d3d12createdevice)
with the `ID3D12Device` interface ID and a null output pointer. This checks feature level 11_0
without creating and immediately releasing a device alongside Flutter's renderer. The adapter
lives through the call and no output storage is needed. `S_FALSE` indicates support. Failed
HRESULTs omit the adapter. No raw pointer or COM interface crosses the adapter. Enumeration is
bounded to 32. The isolated worker still validates actual DirectML initialization and execution.

[`DisplayConfigGetDeviceInfo`](https://learn.microsoft.com/windows/win32/api/winuser/nf-winuser-displayconfiggetdeviceinfo)
receives the header of a zero-initialized, writable `DISPLAYCONFIG_ADAPTER_NAME` with its full
size and the adapter LUID. The packet lives through the synchronous call. Only a hash of the
normalized device path and hardware identifiers leaves the adapter. ROOT display endpoints can
mirror the same GPU. Treat them like pathless entries and prefer identified adapters with matching
hardware descriptors. Distinct hardware paths keep same-model cards separate. Identical descriptors
without a hardware path share one choice. Display names and enumeration indices are never persisted
as identifiers.

## Precision and compatibility

DirectML FP16 inference diverged on the retained corpus. Use FP32 computation from the exact
values of the existing pinned FP16 image weights. `precision.rs` decodes the official ONNX schema,
promotes the 218 FP16 tensors and associated tensor/Cast types, and serializes the graph in worker
memory. No replacement model is downloaded or persisted. Unsupported external data, sparse data,
subgraphs, training graphs, inconsistent tensor sizes and nonfinite weights fail admission.

The DirectML session uses one fixed `1×3×224×224` image, sequential execution, one CPU thread,
disabled memory patterns and disabled CPU execution fallback. These follow the
[DirectML execution-provider requirements](https://onnxruntime.ai/docs/execution-providers/DirectML-ExecutionProvider.html).
The existing 2 GiB process job, tensor bounds, source leases and joined cancellation remain.

GPU features have a separate image-pipeline identity binding both DLL digests and the precision
conversion. The embedding space and CPU text-pipeline identity remain unchanged. Readiness binds
the requested backend's full contract; a CPU worker cannot satisfy GPU readiness.

At startup or after a device failure, `model_transition` replaces a recognized CPU/GPU setup through the
existing configuration transaction. It preserves category definitions, pause state, historical
runs, predictions and legacy decisions. GPU image features are rebuilt on demand; CPU features
remain reusable when switching back. This can require another analysis pass after first enabling
GPU. A pipeline change follows ADR 0034's existing uncalibrated-setup rule: the CPU-only screening
profile is not copied or relabelled as GPU calibration. No new confidence claim is introduced.

## Preferences and distribution

Installation storage schema 4 adds a nullable preferred GPU identifier. A schema 3 switch maps to
automatic (on) or CPU (off), preserving model selection and pending download intent.
Schema upgrades acquire an immediate write transaction before reading
the version again; current-schema readers do not acquire a write lock. Saves require proven native
retirement. The existing desktop
configuration lifecycle joins the previous worker, commits the preference and opens the replacement.
UI failure recovery rereads the saved preference, including a committed save followed by failed
reopening. Catalog schema and source media are unchanged.

`accelerator_distribution.json` pins the two official NuGet archives, three x64 DLLs and six
license/privacy/third-party notices. Development, ZIP and MSI bundles require
`data/classification-accelerator` alongside the separate CPU runtime. Preparation verifies exact
lengths/digests, extracts only selected entries into temporary directories and publishes atomically.
It does not install a system runtime. Microsoft.AI.DirectML's binary uses Microsoft's redistributable
license, not MIT; retain its supplied Windows ML distribution terms and notices. ONNX Runtime is
MIT, ONNX schema and prost are Apache-2.0, and half is MIT/Apache-2.0 (used under Apache-2.0).

Both architectures obtain their CPU DLLs and upstream revision metadata from the official
Microsoft.ML.OnnxRuntime NuGet package. Its x64 DLLs match the original release ZIP byte for byte.
The packager preserves the x64 version and commit files using the NuGet metadata and verifies their
existing hashes. The Windows ARM64 preview uses the same engine versions. Its GPU DLLs come
from the ARM64 entries in the same two DirectML packages as x64. Each architecture's manifests
bind the worker pins and package contents. Switching architectures recognizes the previous run
and selects a new pipeline through the existing configuration transaction. The x64 screening
calibration applies only to its measured CPU pipeline.

The generated ONNX types come from ONNX 1.20.1's `onnx/onnx-ml.proto` descriptor. Regeneration is
owned by `tool/bridge_generate_onnx_schema.ps1`; the generator pins the descriptor digest and prost
version. Schema attribution and the Apache-2.0 license ship through the native-license registry.

## Alternatives, validation and rollback

CPU-only execution remains the user-selectable fallback but leaves the measured acceleration unused.
DirectML FP16 is rejected by numerical comparison. CUDA would restrict the supported hardware;
Windows ML would add deployment and runtime-selection changes beyond this adapter. DirectML is in
sustained engineering; replacing it later must preserve Ame-owned contracts and admission evidence.

Validate numerical agreement and fixed retrieval results, worker retirement, default/migrated
preference, device switching, pipeline separation, unavailable hardware, and complete package
payloads. The [GPU evidence](../acceptance/gpu-analysis-acceleration.md) owns results and limits.

Selecting CPU restores CPU analysis without deleting history. Removing this implementation
requires retaining schema-4 read compatibility or restoring a pre-upgrade installation-settings
backup; an older binary rejects the newer settings version. Do not delete the catalog, cache or user
decisions to roll back. Backend replacement requires a new image-pipeline identity and equivalent
source, isolation, cancellation and distribution guarantees.
