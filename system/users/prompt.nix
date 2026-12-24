# Ajan kullanicilarinin kabuk etiketi.
{ config, lib, ... }:

{
  programs.fish.promptInit = ''
    switch "$USER"
    ${lib.concatStrings (
      lib.mapAttrsToList (name: u: ''
        case ${name}
            set -g __user_color ${u.color}
      '') config.agentUsers
    )}
    end

    if set -q __user_color
        set -g fish_greeting

        function fish_prompt
            set -l last_status $status
            set -l arrow $__user_color
            test $last_status -ne 0
            and set arrow red

            echo
            echo -s (set_color --bold --reverse $__user_color) " $USER " (set_color normal) ' ' (prompt_pwd --dir-length 0)
            echo -n -s (set_color --bold $arrow) '❯ ' (set_color normal)
        end
    end
  '';
}
