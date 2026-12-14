package cn.yooss.mhaptics

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class HapticsPlannerTest {
    private val allPrimitives = HapticPrimitive.values().toSet()
    private val allEffects = PredefinedEffect.values().toSet()

    @Test fun noVibratorProducesNone() {
        val caps = HapticCapabilities(
            sdkInt = 35,
            hasVibrator = false,
            hasAmplitudeControl = true,
            supportedPrimitives = allPrimitives,
            supportedEffects = allEffects,
        )
        for (type in NativeHapticType.values()) {
            assertEquals(HapticPlan.None, HapticsPlanner.plan(type, caps, hasView = true))
        }
    }

    @Test fun oemDeviceWithoutPrimitivesUsesClassicViewFeedbackAndPredefinedEffects() {
        // Matches flagship OEMs like ColorOS/OnePlus (supportedPrimitives = [], supportedEffects = all).
        val caps = HapticCapabilities(
            sdkInt = 37,
            hasVibrator = true,
            hasAmplitudeControl = true,
            supportedPrimitives = emptySet(),
            supportedEffects = allEffects,
        )
        assertEquals(
            HapticPlan.ViewFeedback(ViewHaptic.CLOCK_TICK),
            HapticsPlanner.plan(NativeHapticType.SELECTION, caps, hasView = true),
        )
        assertEquals(
            HapticPlan.ViewFeedback(ViewHaptic.CLOCK_TICK),
            HapticsPlanner.plan(NativeHapticType.TICK, caps, hasView = true),
        )
        assertEquals(
            HapticPlan.ViewFeedback(ViewHaptic.VIRTUAL_KEY),
            HapticsPlanner.plan(NativeHapticType.TOGGLE_ON, caps, hasView = true),
        )
        assertEquals(
            HapticPlan.ViewFeedback(ViewHaptic.CLOCK_TICK),
            HapticsPlanner.plan(NativeHapticType.TOGGLE_OFF, caps, hasView = true),
        )
        assertEquals(
            HapticPlan.ViewFeedback(ViewHaptic.VIRTUAL_KEY),
            HapticsPlanner.plan(NativeHapticType.LIGHT, caps, hasView = true),
        )
        assertEquals(
            HapticPlan.ViewFeedback(ViewHaptic.KEYBOARD_TAP),
            HapticsPlanner.plan(NativeHapticType.MEDIUM, caps, hasView = true),
        )
        assertEquals(
            HapticPlan.Predefined(PredefinedEffect.HEAVY_CLICK),
            HapticsPlanner.plan(NativeHapticType.HEAVY, caps, hasView = true),
        )
        assertEquals(
            HapticPlan.ViewFeedback(ViewHaptic.CONFIRM),
            HapticsPlanner.plan(NativeHapticType.SUCCESS, caps, hasView = true),
        )
        assertEquals(
            HapticPlan.ViewFeedback(ViewHaptic.REJECT),
            HapticsPlanner.plan(NativeHapticType.ERROR, caps, hasView = true),
        )
        // Nuanced types without a dedicated View constant use hardware-baked predefined effects, never OneShot.
        assertEquals(
            HapticPlan.Predefined(PredefinedEffect.TICK),
            HapticsPlanner.plan(NativeHapticType.SOFT, caps, hasView = true),
        )
        assertEquals(
            HapticPlan.Predefined(PredefinedEffect.CLICK),
            HapticsPlanner.plan(NativeHapticType.RIGID, caps, hasView = true),
        )
        assertEquals(
            HapticPlan.Predefined(PredefinedEffect.DOUBLE_CLICK),
            HapticsPlanner.plan(NativeHapticType.WARNING, caps, hasView = true),
        )
    }

    @Test fun pixelStyleDeviceWithPrimitivesUsesApi34ConstantsAndPrimitivesForNuancedTypes() {
        val caps = HapticCapabilities(
            sdkInt = 34,
            hasVibrator = true,
            hasAmplitudeControl = true,
            supportedPrimitives = allPrimitives,
            supportedEffects = allEffects,
        )
        assertEquals(
            HapticPlan.ViewFeedback(ViewHaptic.TOGGLE_ON),
            HapticsPlanner.plan(NativeHapticType.TOGGLE_ON, caps, hasView = true),
        )
        assertEquals(
            HapticPlan.ViewFeedback(ViewHaptic.TOGGLE_OFF),
            HapticsPlanner.plan(NativeHapticType.TOGGLE_OFF, caps, hasView = true),
        )
        assertEquals(
            HapticPlan.ViewFeedback(ViewHaptic.SEGMENT_FREQUENT_TICK),
            HapticsPlanner.plan(NativeHapticType.TICK, caps, hasView = true),
        )
        assertEquals(
            HapticPlan.ViewFeedback(ViewHaptic.CLOCK_TICK),
            HapticsPlanner.plan(NativeHapticType.SELECTION, caps, hasView = true),
        )
        assertEquals(
            HapticPlan.ViewFeedback(ViewHaptic.CONFIRM),
            HapticsPlanner.plan(NativeHapticType.SUCCESS, caps, hasView = true),
        )
        assertEquals(
            HapticPlan.ViewFeedback(ViewHaptic.REJECT),
            HapticsPlanner.plan(NativeHapticType.ERROR, caps, hasView = true),
        )
        assertEquals(
            HapticPlan.Primitives(listOf(PrimitiveStep(HapticPrimitive.THUD, 0.9f))),
            HapticsPlanner.plan(NativeHapticType.HEAVY, caps, hasView = true),
        )
        assertEquals(
            HapticPlan.Primitives(listOf(PrimitiveStep(HapticPrimitive.LOW_TICK, 0.65f))),
            HapticsPlanner.plan(NativeHapticType.SOFT, caps, hasView = true),
        )
        assertEquals(
            HapticPlan.Primitives(listOf(PrimitiveStep(HapticPrimitive.CLICK, 0.88f))),
            HapticsPlanner.plan(NativeHapticType.RIGID, caps, hasView = true),
        )
        assertEquals(
            HapticPlan.Primitives(
                listOf(
                    PrimitiveStep(HapticPrimitive.QUICK_RISE, 0.6f),
                    PrimitiveStep(HapticPrimitive.CLICK, 0.85f, delayMs = 70),
                ),
            ),
            HapticsPlanner.plan(NativeHapticType.WARNING, caps, hasView = true),
        )
    }

    @Test fun headlessUsesPrimitivesThenPredefinedThenAmplitudeFallback() {
        val withPrimitives = HapticCapabilities(
            sdkInt = 34,
            hasVibrator = true,
            hasAmplitudeControl = true,
            supportedPrimitives = allPrimitives,
            supportedEffects = allEffects,
        )
        assertEquals(
            HapticPlan.Primitives(listOf(PrimitiveStep(HapticPrimitive.LOW_TICK, 0.35f))),
            HapticsPlanner.plan(NativeHapticType.TICK, withPrimitives, hasView = false),
        )
        assertEquals(
            HapticPlan.Primitives(
                listOf(
                    PrimitiveStep(HapticPrimitive.CLICK, 0.55f),
                    PrimitiveStep(HapticPrimitive.CLICK, 0.95f, delayMs = 55),
                ),
            ),
            HapticsPlanner.plan(NativeHapticType.SUCCESS, withPrimitives, hasView = false),
        )

        val predefinedOnly = withPrimitives.copy(supportedPrimitives = emptySet())
        assertEquals(
            HapticPlan.Predefined(PredefinedEffect.TICK),
            HapticsPlanner.plan(NativeHapticType.TICK, predefinedOnly, hasView = false),
        )
        assertEquals(
            HapticPlan.Predefined(PredefinedEffect.DOUBLE_CLICK),
            HapticsPlanner.plan(NativeHapticType.SUCCESS, predefinedOnly, hasView = false),
        )

        val amplitudeOnly = HapticCapabilities(
            sdkInt = 28,
            hasVibrator = true,
            hasAmplitudeControl = true,
            supportedPrimitives = emptySet(),
            supportedEffects = emptySet(),
        )
        for (type in NativeHapticType.values()) {
            val plan = HapticsPlanner.plan(type, amplitudeOnly, hasView = false)
            when (plan) {
                is HapticPlan.OneShot -> {
                    assertTrue("$type duration out of range", plan.durationMs in 8L..18L)
                    assertTrue("$type amplitude out of range", plan.amplitude in 40..220)
                }
                is HapticPlan.Waveform -> {
                    assertEquals(plan.timings.size, plan.amplitudes.size)
                }
                else -> throw AssertionError("Expected amplitude fallback for $type, got $plan")
            }
        }
    }

    @Test fun legacyDeviceWithViewNeverDropsToOneShot() {
        val legacy = HapticCapabilities(
            sdkInt = 28,
            hasVibrator = true,
            hasAmplitudeControl = true,
            supportedPrimitives = emptySet(),
            supportedEffects = emptySet(),
        )
        assertEquals(
            HapticPlan.ViewFeedback(ViewHaptic.CLOCK_TICK),
            HapticsPlanner.plan(NativeHapticType.SOFT, legacy, hasView = true),
        )
        assertEquals(
            HapticPlan.ViewFeedback(ViewHaptic.KEYBOARD_TAP),
            HapticsPlanner.plan(NativeHapticType.RIGID, legacy, hasView = true),
        )
        assertEquals(
            HapticPlan.ViewFeedback(ViewHaptic.VIRTUAL_KEY),
            HapticsPlanner.plan(NativeHapticType.SUCCESS, legacy, hasView = true),
        )
        assertEquals(
            HapticPlan.ViewFeedback(ViewHaptic.LONG_PRESS),
            HapticsPlanner.plan(NativeHapticType.HEAVY, legacy, hasView = true),
        )
        assertEquals(
            HapticPlan.ViewFeedback(ViewHaptic.LONG_PRESS),
            HapticsPlanner.plan(NativeHapticType.ERROR, legacy, hasView = true),
        )
    }

    @Test fun preApi26HeadlessWithoutEffectsProducesNone() {
        val api24 = HapticCapabilities(
            sdkInt = 24,
            hasVibrator = true,
            hasAmplitudeControl = false,
            supportedPrimitives = emptySet(),
            supportedEffects = emptySet(),
        )
        assertEquals(
            HapticPlan.None,
            HapticsPlanner.plan(NativeHapticType.SELECTION, api24, hasView = false),
        )
        assertEquals(
            HapticPlan.ViewFeedback(ViewHaptic.CLOCK_TICK),
            HapticsPlanner.plan(NativeHapticType.SELECTION, api24, hasView = true),
        )
    }
}
