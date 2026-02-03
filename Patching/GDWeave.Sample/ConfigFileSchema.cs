using System.Text.Json.Serialization;

namespace PurplePuppy.PuppyPaint;

public class ConfigFileSchema
{
	[JsonInclude]
	public bool Use_Full_Rgb = true;
	public bool Host_Friendly = false;
	public bool Improved_Rainbow_Chalk = false;
	public bool Transparent_Prop_Canvas = true;
	public bool Show_Stamps = true;
	public bool Autosave = true;
}
