#ifndef FLUTTER_PLUGIN_MOODIARY_NATIVE_REMINDER_TAP_H_
#define FLUTTER_PLUGIN_MOODIARY_NATIVE_REMINDER_TAP_H_

namespace moodiary_native {

// A second process launched by this protocol forwards the tap to the running
// instance as kRevealWindowMessage with a non-zero wparam.
inline constexpr wchar_t kReminderTapProtocol[] = L"moodiary-reminder";
inline constexpr wchar_t kRevealWindowMessage[] =
    L"cn.yooss.moodiary.revealWindow";

}  // namespace moodiary_native

#endif  // FLUTTER_PLUGIN_MOODIARY_NATIVE_REMINDER_TAP_H_
