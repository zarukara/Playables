using UnityEngine;
#if !UNITY_LUNA
using UnityEngine.InputSystem;
#endif

namespace InputSystem
{
    public sealed class PlayerInputReader : MonoBehaviour
    {
        public Vector2 ReadMovement()
        {
#if UNITY_LUNA
            // Playworks does not import the project's legacy keyboard axes.
            // Read the same WASD/arrows directly through its supported Input API.
            Vector2 value = new Vector2(
                (Input.GetKey(KeyCode.D) || Input.GetKey(KeyCode.RightArrow) ? 1 : 0)
                    - (Input.GetKey(KeyCode.A) || Input.GetKey(KeyCode.LeftArrow) ? 1 : 0),
                (Input.GetKey(KeyCode.W) || Input.GetKey(KeyCode.UpArrow) ? 1 : 0)
                    - (Input.GetKey(KeyCode.S) || Input.GetKey(KeyCode.DownArrow) ? 1 : 0));
#else
            Vector2 value = Vector2.zero;
            Keyboard keys = Keyboard.current;
            if (keys != null)
            {
                value.x += (keys.dKey.isPressed || keys.rightArrowKey.isPressed ? 1 : 0)
                    - (keys.aKey.isPressed || keys.leftArrowKey.isPressed ? 1 : 0);
                value.y += (keys.wKey.isPressed || keys.upArrowKey.isPressed ? 1 : 0)
                    - (keys.sKey.isPressed || keys.downArrowKey.isPressed ? 1 : 0);
            }
            if (Gamepad.current != null) value += Gamepad.current.leftStick.ReadValue();
#endif
            return Vector2.ClampMagnitude(value, 1);
        }
    }

}
