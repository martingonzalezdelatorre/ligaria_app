@echo off
rem API de Friends contra LocalDB (no toca la base remota ni los user-secrets).
set "ConnectionStrings__LigariaFriends=Server=(localdb)\MSSQLLocalDB;Database=Ligaria_Friends_Dev;Trusted_Connection=True;TrustServerCertificate=True"
dotnet run --project backend\friends\dotnet\src\IberiaTechnology.LigariaFriends.Services.API --urls http://localhost:5153
