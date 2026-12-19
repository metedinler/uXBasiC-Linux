#include once "mir_opcode_id.fbs"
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

Private Function UXBMIRAtomicServiceByKey(ByVal keyId As Integer) As Integer
    Select Case keyId
    Case UXB_OP_LEGACY_ATOMIC_LOAD: Return UXB_MIR_ATOMIC_LOAD
    Case UXB_OP_LEGACY_ATOMIC_STORE: Return UXB_MIR_ATOMIC_STORE
    Case UXB_OP_LEGACY_ATOMIC_ADD: Return UXB_MIR_ATOMIC_ADD
    Case UXB_OP_LEGACY_ATOMIC_SUB: Return UXB_MIR_ATOMIC_SUB
    Case UXB_OP_LEGACY_ATOMIC_EXCHANGE: Return UXB_MIR_ATOMIC_EXCHANGE
    Case UXB_OP_LEGACY_ATOMIC_CAS: Return UXB_MIR_ATOMIC_CAS
    End Select
    Return UXB_MIR_ATOMIC_NONE
End Function

Private Function UXBMIRAtomicService(ByRef nameText As String) As Integer
    Return UXBMIRAtomicServiceByKey(UXBExactOpcodeId(nameText))
End Function

' Source member names are unqualified. Resolve them through the same CALL registry.
Private Function UXBAtomicMemberService(ByRef memberName As String) As Integer
    Dim target As String = "ATOMIC_" & UCase(Trim(memberName))
    Return UXBMIRAtomicService(target)
End Function

Private Function UXBMIRAtomicOperandCount(ByVal service As Integer) As Integer
    If service = UXB_MIR_ATOMIC_LOAD Then Return 2
    If service = UXB_MIR_ATOMIC_CAS Then Return 4
    If service = UXB_MIR_ATOMIC_NONE Then Return 0
    Return 3
End Function

Private Function UXBAtomicMemberArity(ByVal service As Integer) As Integer
    If service = UXB_MIR_ATOMIC_NONE Then Return -1
    Return UXBMIRAtomicOperandCount(service) - 2
End Function
#endif
