from contextlib import closing
from getpass import getpass

import pyodbc


def odbc_value(value):
    return "{" + value.replace("}", "}}") + "}"


server = input("Server name (same as SSMS): ").strip()
username = input("SQL username (press Enter for Windows Authentication): ").strip()

connection_string = (
    "DRIVER={ODBC Driver 18 for SQL Server};"
    f"SERVER={odbc_value(server)};"
    "DATABASE=ClimateWarehouse_dw;"
    "Encrypt=yes;TrustServerCertificate=yes;"
)

if username:
    password = getpass("SQL password: ")
    connection_string += f"UID={odbc_value(username)};PWD={odbc_value(password)};"
else:
    connection_string += "Trusted_Connection=yes;"

with closing(pyodbc.connect(connection_string, timeout=10)) as conn:
    with closing(conn.cursor()) as cursor:
        cursor.execute("""
            SELECT TOP (5)
                c.ISO3,
                c.CountryName,
                f.YearKey,
                f.TerritorialCO2Mt
            FROM gold.FactCountryYear AS f
            JOIN gold.DimCountry AS c ON c.CountryKey = f.CountryKey
            WHERE c.EntityType = 'Country'
              AND f.YearKey = 2022
              AND f.TerritorialCO2Mt IS NOT NULL
            ORDER BY c.ISO3;
        """)

        print("Connected to ClimateWarehouse_dw")
        for row in cursor:
            print(*row, sep=" | ")