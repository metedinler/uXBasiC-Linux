#ifndef UXB_MIR_MEMORY_MODE
#define UXB_MIR_MEMORY_MODE
Const UXB_MEM_INVALID = -1
Const UXB_MEM_AUTO = 0
Const UXB_MEM_VIRTUAL = 1
Const UXB_MEM_NATIVE = 2

Private Function UXBMIRMemoryMode(ByRef spelling As String) As Integer
    Select Case UCase(Trim(spelling))
    Case "AUTO": Return UXB_MEM_AUTO
    Case "VIRTUAL": Return UXB_MEM_VIRTUAL
    Case "NATIVE": Return UXB_MEM_NATIVE
    End Select
    Return UXB_MEM_INVALID
End Function
#endif
