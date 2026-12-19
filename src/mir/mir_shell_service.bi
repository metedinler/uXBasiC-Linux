#include once "mir_opcode_id.fbs"
#ifndef UXB_MIR_SHELL_SERVICE
#define UXB_MIR_SHELL_SERVICE
' Internal selectors. Keep the CALL operand text in the serialized MIR.
Const UXB_MIR_SHELL = 200
Const UXB_MIR_SHELL_NOWAIT = 201
Const UXB_MIR_SHELL_TIMEOUT = 202
Const UXB_MIR_SHELL_RUNPATH = 203
Const UXB_MIR_SHELL_OUTPATH = 204
Const UXB_MIR_SHELL_ERRPATH = 205
Const UXB_MIR_SHELL_OUTVAR = 206
Const UXB_MIR_SHELL_ERRVAR = 207
Const UXB_MIR_SHELL_CODEVAR = 208

Private Function UXBMIRShellServiceByKey(ByVal keyId As Integer) As Integer
    Select Case keyId
    Case UXB_KEY_CALL_SHELL: Return UXB_MIR_SHELL
    Case UXB_KEY_CALL_SHELL_NOWAIT: Return UXB_MIR_SHELL_NOWAIT
    Case UXB_KEY_CALL_SHELL_TIMEOUT: Return UXB_MIR_SHELL_TIMEOUT
    Case UXB_KEY_CALL_SHELL_RUNPATH: Return UXB_MIR_SHELL_RUNPATH
    Case UXB_KEY_CALL_SHELL_OUTPATH: Return UXB_MIR_SHELL_OUTPATH
    Case UXB_KEY_CALL_SHELL_ERRPATH: Return UXB_MIR_SHELL_ERRPATH
    Case UXB_KEY_CALL_SHELL_OUTVAR: Return UXB_MIR_SHELL_OUTVAR
    Case UXB_KEY_CALL_SHELL_ERRVAR: Return UXB_MIR_SHELL_ERRVAR
    Case UXB_KEY_CALL_SHELL_CODEVAR: Return UXB_MIR_SHELL_CODEVAR
    End Select
    Return 0
End Function

Private Function UXBMIRShellService(ByRef targetName As String) As Integer
    Return UXBMIRShellServiceByKey(UXBExactOpcodeId(targetName))
End Function
#endif
