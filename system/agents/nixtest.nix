{ pkgs, ... }:

{
  agents.nixtest = {
    programs = [
      "claude"
      "agy"
    ];
    tools = [ pkgs.nixfmt ];
  };
}
