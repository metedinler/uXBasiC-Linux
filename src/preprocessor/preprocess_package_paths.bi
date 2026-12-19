Private Function UXBPkgBackslash(ByRef p As String) As String
    Dim t As String = Trim(p)
    Dim i As Integer
    For i = 1 To Len(t)
        If Mid(t, i, 1) = "/" Then Mid(t, i, 1) = "\"
    Next i
    Do While Len(t) > 1 And Right(t, 1) = "\"
        t = Left(t, Len(t) - 1)
    Loop
    Return t
End Function

Private Function UXBPkgJoin(ByRef a As String, ByRef b As String) As String
    Dim left1 As String = UXBPkgBackslash(a)
    Dim right1 As String = UXBPkgBackslash(b)
    Do While Left(right1, 1) = "\"
        right1 = Mid(right1, 2)
    Loop
    If left1 = "" Then Return right1
    If right1 = "" Then Return left1
    Return left1 & "\" & right1
End Function

Private Function UXBPkgDirOf(ByRef p As String) As String
    Dim t As String = UXBPkgBackslash(p)
    Dim i As Integer
    For i = Len(t) To 1 Step -1
        If Mid(t, i, 1) = "\" Then Return Left(t, i - 1)
    Next i
    Return ""
End Function
