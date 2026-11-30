# Multi-stage .NET 10 container for the public Banana Zombie Dash API.
FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build
WORKDIR /src
COPY BananaDash.Api.csproj ./
RUN dotnet restore BananaDash.Api.csproj
COPY . ./
RUN dotnet publish BananaDash.Api.csproj -c Release -o /app/publish /p:UseAppHost=false

FROM mcr.microsoft.com/dotnet/aspnet:10.0 AS runtime
WORKDIR /app
COPY --from=build /app/publish ./
ENV ASPNETCORE_URLS=http://0.0.0.0:10000
EXPOSE 10000
ENTRYPOINT ["dotnet", "BananaDash.Api.dll"]
