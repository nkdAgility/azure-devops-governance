function Format-GovernanceVisibleText {
    <#
        .SYNOPSIS
        Makes invisible and look-alike whitespace visible in text a report
        prints: any character that is whitespace or a control or format
        character, other than an ordinary space, becomes \uXXXX.

        Two Azure DevOps area paths can differ only by a non-breaking space
        (U+00A0) and render identically, so a report that prints them raw
        appears to list one path twice. Escaping keeps them distinct on the
        page and tells the team why there are two. Data files are never
        changed; this is for display only.
    #>
    [CmdletBinding()]
    param([AllowEmptyString()][AllowNull()][string]$Text)
    if ([string]::IsNullOrEmpty($Text)) { return $Text }
    $sb = [System.Text.StringBuilder]::new($Text.Length)
    foreach ($ch in $Text.ToCharArray()) {
        $cat = [System.Globalization.CharUnicodeInfo]::GetUnicodeCategory($ch)
        $odd = ($ch -ne ' ') -and ([char]::IsWhiteSpace($ch) -or
               $cat -in [System.Globalization.UnicodeCategory]::Control, [System.Globalization.UnicodeCategory]::Format)
        if ($odd) { [void]$sb.AppendFormat('\u{0:X4}', [int]$ch) } else { [void]$sb.Append($ch) }
    }
    $sb.ToString()
}
