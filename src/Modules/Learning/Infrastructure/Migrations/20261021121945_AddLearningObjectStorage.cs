using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace SkillBridge.Modules.Learning.Infrastructure.Migrations
{
    /// <inheritdoc />
    public partial class AddLearningObjectStorage : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropCheckConstraint(
                name: "ck_material_size",
                schema: "learning",
                table: "session_materials");

            migrationBuilder.AlterColumn<byte[]>(
                name: "data",
                schema: "learning",
                table: "session_materials",
                type: "bytea",
                nullable: true,
                oldClrType: typeof(byte[]),
                oldType: "bytea");

            migrationBuilder.AddColumn<string>(
                name: "object_key",
                schema: "learning",
                table: "session_materials",
                type: "character varying(200)",
                maxLength: 200,
                nullable: true);

            migrationBuilder.AddCheckConstraint(
                name: "ck_material_size",
                schema: "learning",
                table: "session_materials",
                sql: "file_size_bytes BETWEEN 1 AND 10485760 AND ((data IS NOT NULL AND object_key IS NULL AND octet_length(data) = file_size_bytes) OR (data IS NULL AND object_key IS NOT NULL AND length(object_key) > 0))");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.Sql("DO $$ BEGIN IF EXISTS (SELECT 1 FROM learning.session_materials WHERE object_key IS NOT NULL) THEN RAISE EXCEPTION 'Move object-backed learning materials back to bytea before rolling back this migration'; END IF; END $$;");
            migrationBuilder.DropCheckConstraint(
                name: "ck_material_size",
                schema: "learning",
                table: "session_materials");

            migrationBuilder.DropColumn(
                name: "object_key",
                schema: "learning",
                table: "session_materials");

            migrationBuilder.AlterColumn<byte[]>(
                name: "data",
                schema: "learning",
                table: "session_materials",
                type: "bytea",
                nullable: false,
                defaultValue: new byte[0],
                oldClrType: typeof(byte[]),
                oldType: "bytea",
                oldNullable: true);

            migrationBuilder.AddCheckConstraint(
                name: "ck_material_size",
                schema: "learning",
                table: "session_materials",
                sql: "file_size_bytes BETWEEN 1 AND 10485760 AND octet_length(data) = file_size_bytes");
        }
    }
}
