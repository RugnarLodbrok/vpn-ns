def reality_outbound:
  .protocol == "vless" and .streamSettings.security == "reality";

if length != 1 then
  error("Expected one JSON document")
else
  .[0] | (if type == "array" then . else [.] end)
  | map((if has("outbounds") then .outbounds[] else . end) | select(reality_outbound))
  | if length != 1 then error("Expected one VLESS + REALITY outbound") else .[0] end
  | {
      inbounds: [{protocol: "tun", settings: {name: $interface, mtu: $mtu}}],
      outbounds: [{protocol, settings, streamSettings}]
    }
end
