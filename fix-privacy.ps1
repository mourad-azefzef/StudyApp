$path = "backend\Api\Controllers\FriendsController.cs"
$content = Get-Content $path -Raw

$marker = 'public async Task<IActionResult> Put(PrivacyDto dto)'

if ($content.Contains("Valeur de confidentialité invalide.")) {
    Write-Host "Validation déjà présente."
}
else {
    $pos = $content.IndexOf($marker)

    if ($pos -lt 0) {
        Write-Host "ERREUR : méthode Put introuvable."
    }
    else {
        $brace = $content.IndexOf("{", $pos)
        $insert = @"

        if (!Enum.IsDefined(typeof(Visibility), dto.ProfileVisibility) ||
            !Enum.IsDefined(typeof(Visibility), dto.StatsVisibility))
            return BadRequest(new { message = "Valeur de confidentialité invalide." });

"@
        $content = $content.Insert($brace + 1, $insert)
        Set-Content -Path $path -Value $content -Encoding UTF8
        Write-Host "Validation ajoutée."
    }
}

Select-String -Path $path -Pattern "Valeur de confidentialité invalide" -Context 2,2
