#include "single_instance_lock.h"

#include <sddl.h>

#include <string>
#include <vector>

namespace {

std::wstring UserSid(HANDLE process) {
  HANDLE token = nullptr;
  if (!::OpenProcessToken(process, TOKEN_QUERY, &token)) {
    return {};
  }

  DWORD token_user_size = 0;
  ::GetTokenInformation(token, TokenUser, nullptr, 0, &token_user_size);
  if (::GetLastError() != ERROR_INSUFFICIENT_BUFFER || token_user_size == 0) {
    ::CloseHandle(token);
    return {};
  }

  std::vector<BYTE> token_user_buffer(token_user_size);
  if (!::GetTokenInformation(token, TokenUser, token_user_buffer.data(),
                             token_user_size, &token_user_size)) {
    ::CloseHandle(token);
    return {};
  }
  ::CloseHandle(token);

  const auto* token_user =
      reinterpret_cast<const TOKEN_USER*>(token_user_buffer.data());
  LPWSTR sid_text = nullptr;
  if (!::ConvertSidToStringSidW(token_user->User.Sid, &sid_text)) {
    return {};
  }
  std::wstring result(sid_text);
  ::LocalFree(sid_text);
  return result;
}

std::wstring OwnerName(const std::wstring& sid) {
  return L"Local\\Cedarflake.Ame.ActivationOwner." + sid;
}

// Only the catalog client publishes an owner. The updater retains the mutex
// during handoff but is never a destination for file activation.
HANDLE PublishOwner(const std::wstring& sid) {
  const auto name = OwnerName(sid);
  ::SetLastError(ERROR_SUCCESS);
  HANDLE mapping = ::CreateFileMappingW(INVALID_HANDLE_VALUE, nullptr,
                                        PAGE_READWRITE, 0, sizeof(DWORD),
                                        name.c_str());
  if (!mapping) return nullptr;
  if (::GetLastError() != ERROR_ALREADY_EXISTS) {
    auto* pid = static_cast<DWORD*>(
        ::MapViewOfFile(mapping, FILE_MAP_WRITE, 0, 0, sizeof(DWORD)));
    if (pid) {
      *pid = ::GetCurrentProcessId();
      ::UnmapViewOfFile(pid);
      return mapping;
    }
  }
  ::CloseHandle(mapping);
  return nullptr;
}

}  // namespace

bool SingleInstanceLock::IsActivationOwner(DWORD pid) {
  if (!pid) return false;
  const auto sid = UserSid(::GetCurrentProcess());
  if (sid.empty()) return false;
  HANDLE mapping =
      ::OpenFileMappingW(FILE_MAP_READ, FALSE, OwnerName(sid).c_str());
  if (!mapping) return false;
  const auto* owner = static_cast<const DWORD*>(
      ::MapViewOfFile(mapping, FILE_MAP_READ, 0, 0, sizeof(DWORD)));
  const bool matches = owner && *owner == pid;
  if (owner) ::UnmapViewOfFile(owner);
  ::CloseHandle(mapping);
  if (!matches) return false;
  HANDLE process = ::OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, pid);
  if (!process) return false;
  const bool same_user = UserSid(process) == sid;
  ::CloseHandle(process);
  return same_user;
}

SingleInstanceLock::SingleInstanceLock() = default;

SingleInstanceLock::~SingleInstanceLock() { Release(); }

void SingleInstanceLock::Release() {
  if (owner_) {
    ::CloseHandle(owner_);
    owner_ = nullptr;
  }
  if (owns_mutex_) {
    ::ReleaseMutex(mutex_);
  }
  if (mutex_ != nullptr) {
    ::CloseHandle(mutex_);
  }
  mutex_ = nullptr;
  owns_mutex_ = false;
}

bool SingleInstanceLock::RetainForHandoff() {
  if (mutex_ != nullptr) return false;
  const auto user_sid = UserSid(::GetCurrentProcess());
  if (user_sid.empty()) return false;
  const auto name = L"Global\\Cedarflake.Ame.SingleInstance." + user_sid;
  // Keeping the named object alive makes ordinary startup reject competitors
  // after the original process exits, without acquiring or abandoning ownership.
  mutex_ = ::OpenMutexW(SYNCHRONIZE, FALSE, name.c_str());
  return mutex_ != nullptr;
}

SingleInstanceLockResult SingleInstanceLock::Acquire() {
  if (mutex_ != nullptr) {
    return SingleInstanceLockResult::kFailed;
  }

  const std::wstring user_sid = UserSid(::GetCurrentProcess());
  if (user_sid.empty()) {
    return SingleInstanceLockResult::kFailed;
  }
  const std::wstring mutex_name =
      L"Global\\Cedarflake.Ame.SingleInstance." + user_sid;

  ::SetLastError(ERROR_SUCCESS);
  HANDLE mutex = ::CreateMutexW(nullptr, TRUE, mutex_name.c_str());
  if (mutex == nullptr) {
    return SingleInstanceLockResult::kFailed;
  }
  if (::GetLastError() == ERROR_ALREADY_EXISTS) {
    ::CloseHandle(mutex);
    return SingleInstanceLockResult::kAlreadyRunning;
  }

  mutex_ = mutex;
  owns_mutex_ = true;
  owner_ = PublishOwner(user_sid);
  return SingleInstanceLockResult::kAcquired;
}
