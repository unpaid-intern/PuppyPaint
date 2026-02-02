using System.Text.Json.Serialization;

namespace PurplePuppy.PuppyPaint;

public class Config(ConfigFileSchema configFile)
{
	[JsonInclude]
	public bool Use_Full_Rgb = configFile.Use_Full_Rgb;
	public bool Host_Friendly = configFile.Host_Friendly;
	public bool Improved_Rainbow_Chalk = configFile.Improved_Rainbow_Chalk;
	public bool Transparent_Prop_Canvas = configFile.Transparent_Prop_Canvas;
	public bool Show_Stamps = configFile.Show_Stamps;
	public bool Autosave = configFile.Autosave;
}
