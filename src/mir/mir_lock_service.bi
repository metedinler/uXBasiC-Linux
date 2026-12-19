#ifndef UXB_MIR_LOCK_SERVICE
#define UXB_MIR_LOCK_SERVICE
Const UXB_MIR_MUTEX_NEW = 1020
Const UXB_MIR_LOCK_ENTER = 1021
Const UXB_MIR_LOCK_LEAVE = 1022
Const UXB_MIR_LOCK_MARK = 1023
Const UXB_MIR_LOCK_RELEASE_TO = 1024

Private Function UXBMIRLockService(ByRef target As String) As Integer
    Select Case target
    Case "MUTEX_NEW": Return UXB_MIR_MUTEX_NEW
    Case "LOCK_ENTER": Return UXB_MIR_LOCK_ENTER
    Case "LOCK_LEAVE": Return UXB_MIR_LOCK_LEAVE
    Case "LOCK_MARK": Return UXB_MIR_LOCK_MARK
    Case "LOCK_RELEASE_TO": Return UXB_MIR_LOCK_RELEASE_TO
    End Select
    Return 0
End Function

#endif
