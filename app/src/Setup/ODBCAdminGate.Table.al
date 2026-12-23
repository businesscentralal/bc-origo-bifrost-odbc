namespace Origo.Bifrost.ODBC;

/// <summary>
/// Holds no records. Write permission on it marks an ODBC administrator, who alone may switch writes on for a source.
/// Only the permission set BIFROST ODBCAdm ori grants it.
/// </summary>
table 73741260 "ODBC Admin Gate ori"
{
    Access = Internal;
    Caption = 'ODBC Admin Gate', Comment = 'is-IS=ODBC-stjórnendahlið';
    DataClassification = SystemMetadata;

    fields
    {
        field(1; "Primary Key"; Code[10])
        {
            Caption = 'Primary key', Comment = 'is-IS=Aðallykill';
        }
    }

    keys
    {
        key(PK; "Primary Key")
        {
            Clustered = true;
        }
    }
}
