using System.Text.Json.Serialization;

namespace PurplePuppy.Testing;

public class ConfigFileSchema
{
	[JsonInclude]
	public bool Vanilla_Friendly_RGB_Colors = true;
	public bool Improved_Rainbow_Chalk = true;
	public bool Transparent_Prop_Canvas = true;
	public bool Show_Stamps = true;
}
