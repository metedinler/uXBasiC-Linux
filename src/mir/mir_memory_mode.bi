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

Private Function UXBMIRMemoryWidth(ByRef spelling As String) As Integer
    Dim value As String = Trim(spelling)
    If Len(value) <> 1 Then Return 0
    Select Case Asc(value) - 48
    Case 1, 2, 4, 8: Return Asc(value) - 48
    End Select
    Return 0
End Function
#endif
