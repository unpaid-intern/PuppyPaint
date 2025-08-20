using System.Text.Json.Serialization;

namespace PurplePuppy.Testing;

public class Config(ConfigFileSchema configFile)
{
	[JsonInclude]
	public bool Vanilla_Friendly_RGB_Colors = configFile.Vanilla_Friendly_RGB_Colors;
	public bool Improved_Rainbow_Chalk = configFile.Improved_Rainbow_Chalk;
	public bool Transparent_Prop_Canvas = configFile.Transparent_Prop_Canvas;
	public bool Show_Stamps = configFile.Show_Stamps;
}
