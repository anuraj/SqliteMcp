using Xunit;

namespace SqliteMcp.Tests;

public class ResourcesTests
{
    [Fact]
    public void GetSqliteExecPlanUi_ReturnsExecutionPlanHtmlResource()
    {
        var html = Resources.SqliteMcpResources.GetSqliteExecPlanUi();

        Assert.Contains("<!DOCTYPE html>", html, StringComparison.OrdinalIgnoreCase);
        Assert.Contains("<title>Sqlite Execution Plan</title>", html);
        Assert.Contains("id=\"resultContainer\"", html);
    }

    [Fact]
    public void GetSqliteVisualizeUi_ReturnsVisualizationHtmlResource()
    {
        var html = Resources.SqliteMcpResources.GetSqliteVisualizeUi();

        Assert.Contains("<!DOCTYPE html>", html, StringComparison.OrdinalIgnoreCase);
        Assert.Contains("<title>Sqlite Query Visualization</title>", html);
        Assert.Contains("id=\"chart\"", html);
    }

    [Fact]
    public void GetSqliteSkill_ReturnsMigrationSkillResource()
    {
        var skill = Resources.SqliteMcpResources.GetSqliteSkill();

        Assert.Contains("# SQLite to SQL Server Migration", skill);
        Assert.Contains("Migration Workflow", skill);
    }
}