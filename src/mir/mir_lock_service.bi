#include once "mir_opcode_id.fbs"
#ifndef UXB_MIR_LOCK_SERVICE
#define UXB_MIR_LOCK_SERVICE
Const UXB_MIR_MUTEX_NEW = 1020
Const UXB_MIR_LOCK_ENTER = 1021
Const UXB_MIR_LOCK_LEAVE = 1022
Const UXB_MIR_LOCK_MARK = 1023
Const UXB_MIR_LOCK_RELEASE_TO = 1024

Private Function UXBMIRLockServiceByKey(ByVal keyId As Integer) As Integer
    Select Case keyId
    Case UXB_KEY_CALL_MUTEX_NEW: Return UXB_MIR_MUTEX_NEW
    Case UXB_KEY_CALL_LOCK_ENTER: Return UXB_MIR_LOCK_ENTER
    Case UXB_KEY_CALL_LOCK_LEAVE: Return UXB_MIR_LOCK_LEAVE
    Case UXB_KEY_CALL_LOCK_MARK: Return UXB_MIR_LOCK_MARK
    Case UXB_KEY_CALL_LOCK_RELEASE_TO: Return UXB_MIR_LOCK_RELEASE_TO
    End Select
    Return 0
End Function

Private Function UXBMIRLockService(ByRef target As String) As Integer
    Return UXBMIRLockServiceByKey(UXBExactOpcodeId(target))
End Function

#endif
