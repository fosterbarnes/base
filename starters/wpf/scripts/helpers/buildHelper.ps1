function assertProjectTools {
    param($architectures)
    if (!(dotnet --list-sdks | Where-Object { $_ -match '^(1[0-9]|[2-9][0-9])\.' })) {
        throw 'Install the .NET 10 SDK or newer.'
    }
}
