using UnityEngine;
using UnityEngine.EventSystems;
using TouchPhase = UnityEngine.TouchPhase;
#if !UNITY_LUNA
using UnityEngine.InputSystem;
using UnityEngine.InputSystem.Controls;
#endif

namespace InputSystem
{
    // StandaloneInputModule is supported by Playworks. In Unity, feed it from
    // the existing Input System without enabling the old input backend.
    public sealed class UiInputAdapter : BaseInput
    {
#if !UNITY_LUNA
        protected override void Awake()
        {
            base.Awake();
            // inputOverride is not serialized by uGUI, so reconnect after scene load.
            var module = GetComponent<StandaloneInputModule>();
            if (module != null) module.inputOverride = this;
        }

        public override bool mousePresent => Mouse.current != null;
        public override Vector2 mousePosition => Mouse.current != null ? Mouse.current.position.ReadValue() : Vector2.zero;
        public override Vector2 mouseScrollDelta => Mouse.current != null ? Mouse.current.scroll.ReadValue() / 120f : Vector2.zero;
        public override bool GetMouseButton(int button) => MouseButton(button)?.isPressed ?? false;
        public override bool GetMouseButtonDown(int button) => MouseButton(button)?.wasPressedThisFrame ?? false;
        public override bool GetMouseButtonUp(int button) => MouseButton(button)?.wasReleasedThisFrame ?? false;

        private static ButtonControl MouseButton(int button)
        {
            if (Mouse.current == null) return null;
            switch (button)
            {
                case 0: return Mouse.current.leftButton;
                case 1: return Mouse.current.rightButton;
                case 2: return Mouse.current.middleButton;
                default: return null;
            }
        }

        public override float GetAxisRaw(string axisName)
        {
            bool horizontal = axisName == "Horizontal";
            if (!horizontal && axisName != "Vertical") return 0;
            float value = 0;
            var keys = Keyboard.current;
            if (keys != null)
                value = horizontal
                    ? ((keys.rightArrowKey.isPressed || keys.dKey.isPressed ? 1 : 0) - (keys.leftArrowKey.isPressed || keys.aKey.isPressed ? 1 : 0))
                    : ((keys.upArrowKey.isPressed || keys.wKey.isPressed ? 1 : 0) - (keys.downArrowKey.isPressed || keys.sKey.isPressed ? 1 : 0));
            if (Gamepad.current != null)
            {
                Vector2 pad = Gamepad.current.leftStick.ReadValue() + Gamepad.current.dpad.ReadValue();
                value += horizontal ? pad.x : pad.y;
            }
            return Mathf.Clamp(value, -1, 1);
        }

        public override bool GetButtonDown(string buttonName)
        {
            var keys = Keyboard.current;
            var pad = Gamepad.current;
            if (buttonName == "Submit")
                return (keys != null && (keys.enterKey.wasPressedThisFrame || keys.numpadEnterKey.wasPressedThisFrame))
                    || (pad != null && pad.buttonSouth.wasPressedThisFrame);
            if (buttonName == "Cancel")
                return (keys != null && keys.escapeKey.wasPressedThisFrame) || (pad != null && pad.buttonEast.wasPressedThisFrame);
            return false;
        }

        public override bool touchSupported => Touchscreen.current != null;
        public override int touchCount
        {
            get
            {
                if (Touchscreen.current == null) return 0;
                int count = 0;
                foreach (var touch in Touchscreen.current.touches)
                    if (touch.phase.ReadValue() != UnityEngine.InputSystem.TouchPhase.None) count++;
                return count;
            }
        }

        public override Touch GetTouch(int index)
        {
            if (Touchscreen.current == null) return default;
            foreach (var touch in Touchscreen.current.touches)
            {
                var phase = touch.phase.ReadValue();
                if (phase == UnityEngine.InputSystem.TouchPhase.None) continue;
                if (index-- != 0) continue;
                TouchPhase legacyPhase;
                switch (phase)
                {
                    case UnityEngine.InputSystem.TouchPhase.Began: legacyPhase = TouchPhase.Began; break;
                    case UnityEngine.InputSystem.TouchPhase.Moved: legacyPhase = TouchPhase.Moved; break;
                    case UnityEngine.InputSystem.TouchPhase.Ended: legacyPhase = TouchPhase.Ended; break;
                    case UnityEngine.InputSystem.TouchPhase.Canceled: legacyPhase = TouchPhase.Canceled; break;
                    default: legacyPhase = TouchPhase.Stationary; break;
                }
                return new Touch { fingerId = touch.touchId.ReadValue(), position = touch.position.ReadValue(),
                    deltaPosition = touch.delta.ReadValue(), phase = legacyPhase, deltaTime = Time.unscaledDeltaTime };
            }
            return default;
        }
#endif
    }
}
