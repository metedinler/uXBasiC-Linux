#include once "mir_opcode_id.fbs"
#ifndef UXB_MIR_SLOT_SERVICE
#define UXB_MIR_SLOT_SERVICE
' Stable host service IDs. Decode the CALL operand at the MIR boundary.
Const UXB_MIR_SLOT_DEF = 180
Const UXB_MIR_SLOT_BIND = 181
Const UXB_MIR_SLOT_ENABLED = 182
Const UXB_MIR_SLOT_ON = 183
Const UXB_MIR_SLOT_OFF = 184

Private Function UXBMIRSlotServiceByKey(ByVal keyId As Integer) As Integer
    Select Case keyId
    Case UXB_KEY_CALL_SLOT_DEF: Return UXB_MIR_SLOT_DEF
    Case UXB_KEY_CALL_SLOT_BIND: Return UXB_MIR_SLOT_BIND
    Case UXB_KEY_CALL_SLOT_ON: Return UXB_MIR_SLOT_ON
    Case UXB_KEY_CALL_SLOT_OFF: Return UXB_MIR_SLOT_OFF
    End Select
    Return 0
End Function

Private Function UXBMIRSlotService(ByRef nameText As String) As Integer
    Return UXBMIRSlotServiceByKey(UXBExactOpcodeId(UCase(Trim(nameText))))
End Function

#endif
