#include once "mir_opcode_id.fbs"
#ifndef UXB_MIR_PRINT_SERVICE
#define UXB_MIR_PRINT_SERVICE
' Preserve the published WASM host IDs. Semicolon is local only (no host call).
Const UXB_MIR_PRINT_VALUE = 1
Const UXB_MIR_PRINT_LINE = 1000
Const UXB_MIR_PRINT_COMMA = 1001
Const UXB_MIR_PRINT_SPACE = 1002
Const UXB_MIR_PRINT_SEMICOLON = 1003

' CALL targets are already canonical at the emitter/interpreter boundary.
Private Function UXBMIRPrintServiceByKey(ByVal keyId As Integer, ByVal consoleAliases As Integer = 0) As Integer
    Select Case keyId
    Case UXB_OPID_PRINT: Return UXB_MIR_PRINT_VALUE
    Case UXB_OPID_PRINTLN: Return UXB_MIR_PRINT_LINE
    Case UXB_KEY_CALL_PRINT_SEP_COMMA: Return UXB_MIR_PRINT_COMMA
    Case UXB_KEY_CALL_PRINT_SEP_SPACE: Return UXB_MIR_PRINT_SPACE
    Case UXB_KEY_CALL_PRINT_SEP_SEMICOLON: Return UXB_MIR_PRINT_SEMICOLON
    Case UXB_KEY_CALL_CONSOLE_PRINT
        If consoleAliases Then Return UXB_MIR_PRINT_VALUE
    Case UXB_KEY_CALL_CONSOLE_PRINTLN
        If consoleAliases Then Return UXB_MIR_PRINT_LINE
    End Select
    Return 0
End Function

Private Function UXBMIRPrintService(ByRef targetName As String, ByVal consoleAliases As Integer = 0) As Integer
    Return UXBMIRPrintServiceByKey(UXBExactOpcodeId(targetName), consoleAliases)
End Function
#endif
