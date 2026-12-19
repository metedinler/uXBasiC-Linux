#include once "mir_opcode_id.fbs"
#ifndef UXB_MIR_FILE_SERVICE
#define UXB_MIR_FILE_SERVICE
' Stable WASM host IDs. Input is the canonical uppercase CALL operand.
Const UXB_MIR_FILE_OPEN = 50
Const UXB_MIR_FILE_CLOSE = 51
Const UXB_MIR_FILE_GET = 52
Const UXB_MIR_FILE_PUT = 53
Const UXB_MIR_FILE_SEEK = 54
Const UXB_MIR_FILE_EOF = 55
Const UXB_MIR_FILE_LOF = 56
Const UXB_MIR_FILE_INPUTF = 57
Const UXB_MIR_FILE_PRINT_BEGIN = 58
Const UXB_MIR_FILE_PRINT_ITEM = 59
Const UXB_MIR_FILE_PRINT_END = 60

Private Function UXBMIRFileServiceByKey(ByVal keyId As Integer) As Integer
    Select Case keyId
    Case UXB_OPID_OPEN: Return UXB_MIR_FILE_OPEN
    Case UXB_OPID_CLOSE: Return UXB_MIR_FILE_CLOSE
    Case UXB_OPID_GET: Return UXB_MIR_FILE_GET
    Case UXB_OPID_PUT: Return UXB_MIR_FILE_PUT
    Case UXB_OPID_SEEK: Return UXB_MIR_FILE_SEEK
    Case UXB_OPID_EOF: Return UXB_MIR_FILE_EOF
    Case UXB_OPID_LOF: Return UXB_MIR_FILE_LOF
    Case UXB_OPID_INPUTF: Return UXB_MIR_FILE_INPUTF
    Case UXB_KEY_CALL_FILE_PRINT_BEGIN: Return UXB_MIR_FILE_PRINT_BEGIN
    Case UXB_KEY_CALL_FILE_PRINT_ITEM: Return UXB_MIR_FILE_PRINT_ITEM
    Case UXB_KEY_CALL_FILE_PRINT_END: Return UXB_MIR_FILE_PRINT_END
    End Select
    Return 0
End Function

Private Function UXBMIRFileService(ByRef targetName As String) As Integer
    Return UXBMIRFileServiceByKey(UXBExactOpcodeId(targetName))
End Function
#endif
