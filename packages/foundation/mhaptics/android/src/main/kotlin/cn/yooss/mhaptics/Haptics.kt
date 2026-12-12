package cn.yooss.mhaptics

import android.annotation.SuppressLint
import android.app.Activity
import android.content.Context
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings
import android.view.HapticFeedbackConstants
import android.view.View

internal enum class HapticPrimitive {
    CLICK,
    TICK,
    LOW_TICK,
    THUD,
    QUICK_RISE,
}

internal enum class PredefinedEffect {
    TICK,
    CLICK,
    HEAVY_CLICK,
    DOUBLE_CLICK,
}

internal enum class ViewHaptic {
    TOGGLE_ON,
    TOGGLE_OFF,
    SEGMENT_FREQUENT_TICK,
    CLOCK_TICK,
    VIRTUAL_KEY,
    KEYBOARD_TAP,
    CONTEXT_CLICK,
    CONFIRM,
    REJECT,
    LONG_PRESS,
}

internal data class PrimitiveStep(
    val primitive: HapticPrimitive,
    val scale: Float,
    val delayMs: Int = 0,
)

internal data class HapticCapabilities(
    val sdkInt: Int,
    val hasVibrator: Boolean,
    val hasAmplitudeControl: Boolean,
    val supportedPrimitives: Set<HapticPrimitive>,
    val supportedEffects: Set<PredefinedEffect> = emptySet(),
)

internal sealed interface HapticPlan {
    data object None : HapticPlan
    data class ViewFeedback(val feedback: ViewHaptic) : HapticPlan
    data class Primitives(val steps: List<PrimitiveStep>) : HapticPlan
    data class Predefined(val effect: PredefinedEffect) : HapticPlan
    data class OneShot(val durationMs: Long, val amplitude: Int) : HapticPlan
    data class Waveform(val timings: LongArray, val amplitudes: IntArray) : HapticPlan {
        override fun equals(other: Any?): Boolean {
            if (this === other) return true
            if (other !is Waveform) return false
            return timings.contentEquals(other.timings) && amplitudes.contentEquals(other.amplitudes)
        }

        override fun hashCode(): Int = 31 * timings.contentHashCode() + amplitudes.contentHashCode()
    }
}

/**
 * Pure-logic haptic planner following Google's Android Haptics API priority:
 * 1. [View.performHapticFeedback] with [HapticFeedbackConstants] for standard UI
 *    semantics so OEM LRA tuning (e.g. O-Haptics, OneUI, Mi Haptics, Pixel Clear
 *    Haptics) is always hit first.
 * 2. API 31+ [VibrationEffect.Composition] primitives for nuanced textures when
 *    the actuator HAL actually implements per-primitive support.
 * 3. API 29+ [VibrationEffect.createPredefined] hardware-baked waveforms.
 * 4. API 26+ amplitude-controlled short pulses strictly as a last-resort fallback.
 */
internal object HapticsPlanner {
    fun plan(
        type: NativeHapticType,
        capabilities: HapticCapabilities,
        hasView: Boolean,
    ): HapticPlan {
        if (!capabilities.hasVibrator) return HapticPlan.None

        if (hasView) {
            standardViewFeedback(type, capabilities)?.let {
                return HapticPlan.ViewFeedback(it)
            }
        }

        if (capabilities.sdkInt >= 31) {
            primitiveSteps(type, capabilities)?.let { return HapticPlan.Primitives(it) }
        }

        if (capabilities.sdkInt >= 29) {
            predefinedEffect(type, capabilities)?.let { return HapticPlan.Predefined(it) }
        }

        // Fallback to View.performHapticFeedback before dropping to raw timed pulses.
        if (hasView) {
            return HapticPlan.ViewFeedback(fallbackViewFeedback(type, capabilities.sdkInt))
        }

        if (capabilities.sdkInt >= 26 && capabilities.hasAmplitudeControl) {
            return amplitudePlan(type)
        }

        return HapticPlan.None
    }

    private fun standardViewFeedback(
        type: NativeHapticType,
        capabilities: HapticCapabilities,
    ): ViewHaptic? {
        // Only opt into API 34 constants (TOGGLE_ON/OFF, SEGMENT_FREQUENT_TICK) on
        // devices that implement the modern AOSP primitives HAL; other OEMs (such as
        // ColorOS O-Haptics) attach their flagship waveforms to classic constants.
        val hasApi34PrimitiveHal =
            capabilities.sdkInt >= 34 && capabilities.supportedPrimitives.isNotEmpty()
        return when (type) {
            NativeHapticType.SELECTION -> ViewHaptic.CLOCK_TICK
            NativeHapticType.TICK ->
                if (hasApi34PrimitiveHal && HapticPrimitive.LOW_TICK in capabilities.supportedPrimitives) {
                    ViewHaptic.SEGMENT_FREQUENT_TICK
                } else {
                    ViewHaptic.CLOCK_TICK
                }
            NativeHapticType.TOGGLE_ON ->
                if (hasApi34PrimitiveHal) ViewHaptic.TOGGLE_ON else ViewHaptic.VIRTUAL_KEY
            NativeHapticType.TOGGLE_OFF ->
                if (hasApi34PrimitiveHal) ViewHaptic.TOGGLE_OFF else ViewHaptic.CLOCK_TICK
            NativeHapticType.LIGHT -> ViewHaptic.VIRTUAL_KEY
            NativeHapticType.MEDIUM -> ViewHaptic.KEYBOARD_TAP
            NativeHapticType.HEAVY -> ViewHaptic.CONTEXT_CLICK
            NativeHapticType.SUCCESS ->
                if (capabilities.sdkInt >= 30) ViewHaptic.CONFIRM else ViewHaptic.VIRTUAL_KEY
            NativeHapticType.ERROR ->
                if (capabilities.sdkInt >= 30) ViewHaptic.REJECT else ViewHaptic.LONG_PRESS
            // Nuanced semantics without a dedicated standard View constant: let
            // hardware primitives / predefined effects handle them first.
            NativeHapticType.SOFT,
            NativeHapticType.RIGID,
            NativeHapticType.WARNING,
            -> null
        }
    }

    private fun primitiveSteps(
        type: NativeHapticType,
        capabilities: HapticCapabilities,
    ): List<PrimitiveStep>? {
        val supported = capabilities.supportedPrimitives
        val hasClick = HapticPrimitive.CLICK in supported
        val hasTick = HapticPrimitive.TICK in supported
        val hasLowTick = HapticPrimitive.LOW_TICK in supported
        val hasThud = HapticPrimitive.THUD in supported
        val hasQuickRise = HapticPrimitive.QUICK_RISE in supported

        return when (type) {
            NativeHapticType.TICK -> when {
                hasLowTick -> listOf(PrimitiveStep(HapticPrimitive.LOW_TICK, 0.35f))
                hasTick -> listOf(PrimitiveStep(HapticPrimitive.TICK, 0.4f))
                else -> null
            }
            NativeHapticType.SELECTION -> when {
                hasTick -> listOf(PrimitiveStep(HapticPrimitive.TICK, 0.55f))
                else -> null
            }
            NativeHapticType.TOGGLE_ON -> when {
                hasClick -> listOf(PrimitiveStep(HapticPrimitive.CLICK, 0.75f))
                else -> null
            }
            NativeHapticType.TOGGLE_OFF -> when {
                hasLowTick -> listOf(PrimitiveStep(HapticPrimitive.LOW_TICK, 0.55f))
                hasTick -> listOf(PrimitiveStep(HapticPrimitive.TICK, 0.45f))
                else -> null
            }
            NativeHapticType.LIGHT -> when {
                hasTick -> listOf(PrimitiveStep(HapticPrimitive.TICK, 0.6f))
                else -> null
            }
            NativeHapticType.MEDIUM -> when {
                hasClick -> listOf(PrimitiveStep(HapticPrimitive.CLICK, 0.75f))
                else -> null
            }
            NativeHapticType.HEAVY -> when {
                hasThud -> listOf(PrimitiveStep(HapticPrimitive.THUD, 0.9f))
                hasClick -> listOf(PrimitiveStep(HapticPrimitive.CLICK, 1.0f))
                else -> null
            }
            NativeHapticType.SOFT -> when {
                hasLowTick -> listOf(PrimitiveStep(HapticPrimitive.LOW_TICK, 0.65f))
                hasTick -> listOf(PrimitiveStep(HapticPrimitive.TICK, 0.55f))
                else -> null
            }
            NativeHapticType.RIGID -> when {
                hasClick -> listOf(PrimitiveStep(HapticPrimitive.CLICK, 0.88f))
                else -> null
            }
            NativeHapticType.SUCCESS -> when {
                hasClick -> listOf(
                    PrimitiveStep(HapticPrimitive.CLICK, 0.55f),
                    PrimitiveStep(HapticPrimitive.CLICK, 0.95f, delayMs = 55),
                )
                else -> null
            }
            NativeHapticType.WARNING -> when {
                hasQuickRise && hasClick -> listOf(
                    PrimitiveStep(HapticPrimitive.QUICK_RISE, 0.6f),
                    PrimitiveStep(HapticPrimitive.CLICK, 0.85f, delayMs = 70),
                )
                hasTick && hasClick -> listOf(
                    PrimitiveStep(HapticPrimitive.TICK, 0.65f),
                    PrimitiveStep(HapticPrimitive.CLICK, 0.85f, delayMs = 70),
                )
                else -> null
            }
            NativeHapticType.ERROR -> when {
                hasClick -> listOf(
                    PrimitiveStep(HapticPrimitive.CLICK, 0.75f),
                    PrimitiveStep(HapticPrimitive.CLICK, 1.0f, delayMs = 45),
                    PrimitiveStep(HapticPrimitive.CLICK, 0.6f, delayMs = 45),
                )
                else -> null
            }
        }
    }

    private fun predefinedEffect(
        type: NativeHapticType,
        capabilities: HapticCapabilities,
    ): PredefinedEffect? {
        val desired = when (type) {
            NativeHapticType.TICK,
            NativeHapticType.SELECTION,
            NativeHapticType.TOGGLE_OFF,
            NativeHapticType.LIGHT,
            NativeHapticType.SOFT,
            -> PredefinedEffect.TICK
            NativeHapticType.TOGGLE_ON,
            NativeHapticType.MEDIUM,
            NativeHapticType.RIGID,
            -> PredefinedEffect.CLICK
            NativeHapticType.HEAVY -> PredefinedEffect.HEAVY_CLICK
            NativeHapticType.SUCCESS,
            NativeHapticType.WARNING,
            NativeHapticType.ERROR,
            -> PredefinedEffect.DOUBLE_CLICK
        }
        // API 30+ probes exact support via areEffectsSupported; API 29 uses the standard predefined API directly.
        if (capabilities.sdkInt >= 30 && desired !in capabilities.supportedEffects) {
            return null
        }
        return desired
    }

    private fun amplitudePlan(type: NativeHapticType): HapticPlan = when (type) {
        NativeHapticType.TICK -> HapticPlan.OneShot(durationMs = 8L, amplitude = 45)
        NativeHapticType.SELECTION -> HapticPlan.OneShot(durationMs = 10L, amplitude = 75)
        NativeHapticType.TOGGLE_OFF -> HapticPlan.OneShot(durationMs = 10L, amplitude = 65)
        NativeHapticType.TOGGLE_ON -> HapticPlan.OneShot(durationMs = 12L, amplitude = 125)
        NativeHapticType.LIGHT -> HapticPlan.OneShot(durationMs = 10L, amplitude = 90)
        NativeHapticType.SOFT -> HapticPlan.OneShot(durationMs = 14L, amplitude = 80)
        NativeHapticType.MEDIUM -> HapticPlan.OneShot(durationMs = 12L, amplitude = 145)
        NativeHapticType.RIGID -> HapticPlan.OneShot(durationMs = 10L, amplitude = 185)
        NativeHapticType.HEAVY -> HapticPlan.OneShot(durationMs = 18L, amplitude = 220)
        NativeHapticType.SUCCESS -> HapticPlan.Waveform(
            timings = longArrayOf(0L, 10L, 55L, 14L),
            amplitudes = intArrayOf(0, 105, 0, 200),
        )
        NativeHapticType.WARNING -> HapticPlan.Waveform(
            timings = longArrayOf(0L, 10L, 8L, 65L, 14L),
            amplitudes = intArrayOf(0, 80, 135, 0, 190),
        )
        NativeHapticType.ERROR -> HapticPlan.Waveform(
            timings = longArrayOf(0L, 12L, 45L, 16L, 45L, 10L),
            amplitudes = intArrayOf(0, 155, 0, 220, 0, 120),
        )
    }

    private fun fallbackViewFeedback(type: NativeHapticType, sdkInt: Int): ViewHaptic = when (type) {
        NativeHapticType.TICK,
        NativeHapticType.SELECTION,
        NativeHapticType.TOGGLE_OFF,
        NativeHapticType.SOFT,
        -> ViewHaptic.CLOCK_TICK
        NativeHapticType.TOGGLE_ON,
        NativeHapticType.LIGHT,
        -> ViewHaptic.VIRTUAL_KEY
        NativeHapticType.MEDIUM,
        NativeHapticType.RIGID,
        NativeHapticType.WARNING,
        -> ViewHaptic.KEYBOARD_TAP
        NativeHapticType.HEAVY -> ViewHaptic.CONTEXT_CLICK
        NativeHapticType.SUCCESS -> if (sdkInt >= 30) ViewHaptic.CONFIRM else ViewHaptic.VIRTUAL_KEY
        NativeHapticType.ERROR -> if (sdkInt >= 30) ViewHaptic.REJECT else ViewHaptic.LONG_PRESS
    }
}

class Haptics(private val context: Context) : HapticsApi {
    var activity: Activity? = null

    private val mainHandler = Handler(Looper.getMainLooper())

    private val vibrator: Vibrator? by lazy { resolveVibrator(context) }

    private val capabilities: HapticCapabilities by lazy { probeCapabilities(vibrator) }

    private val touchAttributes: VibrationAttributes? by lazy {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            VibrationAttributes.Builder()
                .setUsage(VibrationAttributes.USAGE_TOUCH)
                .build()
        } else {
            null
        }
    }

    override fun trigger(type: NativeHapticType) {
        val view = activity?.window?.decorView
        when (val plan = HapticsPlanner.plan(type, capabilities, hasView = view != null)) {
            HapticPlan.None -> Unit
            is HapticPlan.ViewFeedback -> if (view != null) {
                performViewFeedback(view, plan.feedback)
            }
            is HapticPlan.Primitives -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    composePrimitives(plan.steps)?.let(::vibrate)
                }
            }
            is HapticPlan.Predefined -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    vibrate(VibrationEffect.createPredefined(toAndroidPredefinedEffect(plan.effect)))
                }
            }
            is HapticPlan.OneShot -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    vibrate(VibrationEffect.createOneShot(plan.durationMs, plan.amplitude))
                }
            }
            is HapticPlan.Waveform -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    vibrate(VibrationEffect.createWaveform(plan.timings, plan.amplitudes, -1))
                }
            }
        }
    }

    private fun performViewFeedback(view: View, feedback: ViewHaptic) {
        val constant = toAndroidConstant(feedback)
        val perform = {
            // Omit FLAG_IGNORE_GLOBAL_SETTING so system touch-feedback settings are always respected.
            view.performHapticFeedback(constant)
            Unit
        }
        if (Looper.myLooper() == Looper.getMainLooper()) {
            perform()
        } else {
            mainHandler.post(perform)
        }
    }

    @SuppressLint("MissingPermission")
    private fun vibrate(effect: VibrationEffect) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val deviceVibrator = vibrator ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val attributes = touchAttributes ?: return
            runCatching { deviceVibrator.vibrate(effect, attributes) }
        } else {
            if (!isLegacyHapticFeedbackEnabled()) return
            @Suppress("DEPRECATION")
            runCatching { deviceVibrator.vibrate(effect) }
        }
    }

    private fun isLegacyHapticFeedbackEnabled(): Boolean = runCatching {
        @Suppress("DEPRECATION")
        Settings.System.getInt(
            context.contentResolver,
            Settings.System.HAPTIC_FEEDBACK_ENABLED,
            1,
        ) != 0
    }.getOrDefault(true)

    private fun composePrimitives(steps: List<PrimitiveStep>): VibrationEffect? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R || steps.isEmpty()) return null
        val composition = VibrationEffect.startComposition()
        for (step in steps) {
            val primitiveId = toAndroidPrimitive(step.primitive) ?: return null
            composition.addPrimitive(primitiveId, step.scale, step.delayMs)
        }
        return composition.compose()
    }

    private fun toAndroidPrimitive(primitive: HapticPrimitive): Int? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return null
        return when (primitive) {
            HapticPrimitive.CLICK -> VibrationEffect.Composition.PRIMITIVE_CLICK
            HapticPrimitive.TICK -> VibrationEffect.Composition.PRIMITIVE_TICK
            HapticPrimitive.QUICK_RISE -> VibrationEffect.Composition.PRIMITIVE_QUICK_RISE
            HapticPrimitive.LOW_TICK -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                VibrationEffect.Composition.PRIMITIVE_LOW_TICK
            } else {
                null
            }
            HapticPrimitive.THUD -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                VibrationEffect.Composition.PRIMITIVE_THUD
            } else {
                null
            }
        }
    }

    private fun toAndroidPredefinedEffect(effect: PredefinedEffect): Int =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            when (effect) {
                PredefinedEffect.TICK -> VibrationEffect.EFFECT_TICK
                PredefinedEffect.CLICK -> VibrationEffect.EFFECT_CLICK
                PredefinedEffect.HEAVY_CLICK -> VibrationEffect.EFFECT_HEAVY_CLICK
                PredefinedEffect.DOUBLE_CLICK -> VibrationEffect.EFFECT_DOUBLE_CLICK
            }
        } else {
            0
        }

    private fun toAndroidConstant(feedback: ViewHaptic): Int = when (feedback) {
        ViewHaptic.TOGGLE_ON -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            HapticFeedbackConstants.TOGGLE_ON
        } else {
            HapticFeedbackConstants.VIRTUAL_KEY
        }
        ViewHaptic.TOGGLE_OFF -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            HapticFeedbackConstants.TOGGLE_OFF
        } else {
            HapticFeedbackConstants.CLOCK_TICK
        }
        ViewHaptic.SEGMENT_FREQUENT_TICK -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            HapticFeedbackConstants.SEGMENT_FREQUENT_TICK
        } else {
            HapticFeedbackConstants.CLOCK_TICK
        }
        ViewHaptic.CLOCK_TICK -> HapticFeedbackConstants.CLOCK_TICK
        ViewHaptic.VIRTUAL_KEY -> HapticFeedbackConstants.VIRTUAL_KEY
        ViewHaptic.KEYBOARD_TAP -> HapticFeedbackConstants.KEYBOARD_TAP
        ViewHaptic.CONTEXT_CLICK -> HapticFeedbackConstants.CONTEXT_CLICK
        ViewHaptic.CONFIRM -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            HapticFeedbackConstants.CONFIRM
        } else {
            HapticFeedbackConstants.VIRTUAL_KEY
        }
        ViewHaptic.REJECT -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            HapticFeedbackConstants.REJECT
        } else {
            HapticFeedbackConstants.LONG_PRESS
        }
        ViewHaptic.LONG_PRESS -> HapticFeedbackConstants.LONG_PRESS
    }

    companion object {
        private fun resolveVibrator(context: Context): Vibrator? =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                (context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager)
                    ?.defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
            }

        private fun probeCapabilities(vibrator: Vibrator?): HapticCapabilities {
            val sdkInt = Build.VERSION.SDK_INT
            if (vibrator == null || !vibrator.hasVibrator()) {
                return HapticCapabilities(
                    sdkInt = sdkInt,
                    hasVibrator = false,
                    hasAmplitudeControl = false,
                    supportedPrimitives = emptySet(),
                    supportedEffects = emptySet(),
                )
            }
            val supportedPrimitives = mutableSetOf<HapticPrimitive>()
            if (sdkInt >= Build.VERSION_CODES.S) {
                val probed = listOf(
                    HapticPrimitive.CLICK to VibrationEffect.Composition.PRIMITIVE_CLICK,
                    HapticPrimitive.TICK to VibrationEffect.Composition.PRIMITIVE_TICK,
                    HapticPrimitive.QUICK_RISE to VibrationEffect.Composition.PRIMITIVE_QUICK_RISE,
                    HapticPrimitive.LOW_TICK to VibrationEffect.Composition.PRIMITIVE_LOW_TICK,
                    HapticPrimitive.THUD to VibrationEffect.Composition.PRIMITIVE_THUD,
                )
                val flags = runCatching {
                    vibrator.arePrimitivesSupported(*probed.map { it.second }.toIntArray())
                }.getOrNull()
                if (flags != null) {
                    probed.forEachIndexed { index, (primitive, _) ->
                        if (flags.getOrNull(index) == true) supportedPrimitives += primitive
                    }
                }
            }
            val supportedEffects = mutableSetOf<PredefinedEffect>()
            if (sdkInt >= Build.VERSION_CODES.R) {
                val probedEffects = listOf(
                    PredefinedEffect.TICK to VibrationEffect.EFFECT_TICK,
                    PredefinedEffect.CLICK to VibrationEffect.EFFECT_CLICK,
                    PredefinedEffect.HEAVY_CLICK to VibrationEffect.EFFECT_HEAVY_CLICK,
                    PredefinedEffect.DOUBLE_CLICK to VibrationEffect.EFFECT_DOUBLE_CLICK,
                )
                val results = runCatching {
                    vibrator.areEffectsSupported(*probedEffects.map { it.second }.toIntArray())
                }.getOrNull()
                if (results != null) {
                    probedEffects.forEachIndexed { index, (effect, _) ->
                        if (results.getOrNull(index) == Vibrator.VIBRATION_EFFECT_SUPPORT_YES) {
                            supportedEffects += effect
                        }
                    }
                }
            }
            val hasAmplitudeControl = if (sdkInt >= Build.VERSION_CODES.O) {
                runCatching { vibrator.hasAmplitudeControl() }.getOrDefault(false)
            } else {
                false
            }
            return HapticCapabilities(
                sdkInt = sdkInt,
                hasVibrator = true,
                hasAmplitudeControl = hasAmplitudeControl,
                supportedPrimitives = supportedPrimitives,
                supportedEffects = supportedEffects,
            )
        }
    }
}
