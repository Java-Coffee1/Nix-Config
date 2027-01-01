{ pkgs, ... }:

{
  # Mango equivalent of app-focus-or-launch.nix for the macropad's MACRO(n)
  # binds (mango/conf/config.conf): focuses an existing window via mmsg/jq,
  # otherwise falls back to launching it. mmsg ships inside the mango
  # package itself, installed system-wide once programs.mango.enable = true.
  environment.systemPackages = [
    (pkgs.writeShellApplication {
      name = "mango-app-focus-or-launch";
      runtimeInputs = [ pkgs.jq ];
      text = ''
        usage() {
          echo "usage: mango-app-focus-or-launch <appid|title> <pattern> <command> [args...]" >&2
          exit 1
        }

        [ $# -ge 3 ] || usage
        field="$1"
        pattern="$2"
        shift 2

        case "$field" in
          appid | title) ;;
          *) usage ;;
        esac

        id=$(
          mmsg get all-clients |
            jq -r --arg field "$field" --arg pattern "$pattern" \
              '.[] | select(.[$field] | test($pattern; "i")) | .id' |
            head -n1
        )

        if [ -n "$id" ]; then
          mmsg dispatch focusid "client,$id"
        else
          exec "$@"
        fi
      '';
    })
  ];
}
