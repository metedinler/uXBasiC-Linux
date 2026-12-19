#ifndef UXB_MIR_ATOMIC_BI
#define UXB_MIR_ATOMIC_BI
Enum UXBMIRAtomicOp
    UXB_MIR_ATOMIC_NONE
    UXB_MIR_ATOMIC_LOAD
    UXB_MIR_ATOMIC_STORE
    UXB_MIR_ATOMIC_ADD
    UXB_MIR_ATOMIC_SUB
    UXB_MIR_ATOMIC_EXCHANGE
    UXB_MIR_ATOMIC_CAS
End Enum

Private Function UXBMIRAtomicService(ByRef nameText As String) As Integer
    Select Case nameText
    Case "ATOMIC_LOAD": Return UXB_MIR_ATOMIC_LOAD
    Case "ATOMIC_STORE": Return UXB_MIR_ATOMIC_STORE
    Case "ATOMIC_ADD": Return UXB_MIR_ATOMIC_ADD
    Case "ATOMIC_SUB": Return UXB_MIR_ATOMIC_SUB
    Case "ATOMIC_EXCHANGE": Return UXB_MIR_ATOMIC_EXCHANGE
    Case "ATOMIC_CAS": Return UXB_MIR_ATOMIC_CAS
    End Select
    Return UXB_MIR_ATOMIC_NONE
End Function

Private Function UXBMIRAtomicOperandCount(ByVal service As Integer) As Integer
    If service = UXB_MIR_ATOMIC_LOAD Then Return 2
    If service = UXB_MIR_ATOMIC_CAS Then Return 4
    Return 3
End Function
#endif
