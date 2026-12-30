using System.ComponentModel;
using ModelContextProtocol.Server;

namespace SqliteMcp.Resources
{
    [McpServerResourceType]
    public sealed class SqliteMcpResources
    {
        // Matches the "UI" folder casing preserved by the Content item in SqliteMcp.csproj;
        // must stay in sync since Linux file systems are case-sensitive.
        private static readonly string UiDir = Path.Combine(AppContext.BaseDirectory, "UI");

        [McpServerResource(UriTemplate = "ui://sqlite-app/execution-plan", Name = "sqlite-exec-plan-ui", MimeType = "text/html;profile=mcp-app")]
        [Description("Interactive SQLite execution plan UI")]
        public static string GetSqliteExecPlanUi() => File.ReadAllText(Path.Combine(UiDir, "exec_plan.html"));

        [McpServerResource(UriTemplate = "ui://sqlite-app/visualize",
            Name = "sqlite-visualize-ui", MimeType = "text/html;profile=mcp-app")]
        [Description("Interactive SQLite Query visualization UI")]
        public static string GetSqliteVisualizeUi() =>
            File.ReadAllText(Path.Combine(UiDir, "visualize.html"));

        [McpServerResource(
            UriTemplate = "skill://sqlite-to-sqlserver/SKILL.md",
            Name = "sqlite-to-sqlserver",
            MimeType = "text/markdown")]
        [Description("Operational playbook for migrating SQLite databases to SQL Server.")]
        public static string GetSqliteSkill()
        {
            var path = Path.Combine(AppContext.BaseDirectory, "Skills", "sqlite-to-sqlserver", "SKILL.md");
            return File.ReadAllText(path);
        }

    }
}