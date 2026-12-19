#include once "../mir/mir_atomic_service.bi"
Const UXB_WEB_ATOMIC_NONE = UXB_MIR_ATOMIC_NONE
Const UXB_WEB_ATOMIC_LOAD = UXB_MIR_ATOMIC_LOAD
Const UXB_WEB_ATOMIC_STORE = UXB_MIR_ATOMIC_STORE
Const UXB_WEB_ATOMIC_ADD = UXB_MIR_ATOMIC_ADD
Const UXB_WEB_ATOMIC_SUB = UXB_MIR_ATOMIC_SUB
Const UXB_WEB_ATOMIC_EXCHANGE = UXB_MIR_ATOMIC_EXCHANGE
Const UXB_WEB_ATOMIC_CAS = UXB_MIR_ATOMIC_CAS
Private Function UXBWebAtomicService(ByRef nameText As String) As Integer
    Return UXBMIRAtomicService(nameText)
End Function
Private Function UXBWebAtomicOperandCount(ByVal service As Integer) As Integer
    Return UXBMIRAtomicOperandCount(service)
End Function
