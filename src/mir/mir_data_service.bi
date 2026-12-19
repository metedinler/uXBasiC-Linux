#include once "mir_opcode_id.fbs"
' Preserve the WASM host ABI and the serialized CALL names.
Const UXB_MIR_DATA_APPEND = 160
Const UXB_MIR_DATA_READ = 161
Const UXB_MIR_DATA_RESTORE = 162

Private Function UXBMIRDataServiceByKey(ByVal keyId As Integer) As Integer
    Select Case keyId
    Case UXB_KEY_CALL_DATA_APPEND: Return UXB_MIR_DATA_APPEND
    Case UXB_KEY_CALL_DATA_READ: Return UXB_MIR_DATA_READ
    Case UXB_KEY_CALL_DATA_RESTORE: Return UXB_MIR_DATA_RESTORE
    End Select
    Return 0
End Function

Private Function UXBMIRDataService(ByVal spelling As String) As Integer
    Return UXBMIRDataServiceByKey(UXBExactOpcodeId(UCase(Trim(spelling))))
End Function
