# Remote PC Power Switch

Turn a desktop PC on or off remotely by briefly closing the motherboard's `PWR_SW` front panel header with an isolated relay controlled by a NodeMCU ESP8266. Remote access runs over Tailscale with no port forwarding.

## Wiring Diagram

![Remote PC Power Switch Wiring Diagram](docs/wiring.svg)

*(Source files: [docs/wiring.svg](docs/wiring.svg) · Mermaid fallback: [docs/wiring.mmd](docs/wiring.mmd))*

Build in two phases: get Phase 1 (`esphome/pc-power-phase1.yaml`) flashed, bench-tested, and working first. Only then enable Phase 2 (20x4 I2C LCD + PC online status in `esphome/pc-power.yaml`).

---

## a. Parts List

| Item | Specification / Notes |
| --- | --- |
| NodeMCU ESP8266 | ESP-12E/F module (`nodemcuv2`), D0–D8 labels, micro-USB |
| 5V single-channel relay module | JQC-3FF-S-Z (10A 250VAC), 3-pin header (`IN`, `GND`, `VCC`), screw terminals (`NO`, `COM`, `NC`), dry contact |
| Breadboard and jumper wires | Male-to-female / female-to-female as needed |
| Micro-USB data cable | Must carry data lines for flashing (charge-only cables will fail) |
| 5V standby USB power source | **UNCONFIRMED** (motherboard standby USB port or separate 5V USB wall charger; confirm in section c) |
| Docker host (Ubuntu VM) | Running ESPHome dashboard on port 6052 and joined to Tailscale |
| Laptop with Chrome | Used for the first USB flash via `web.esphome.io` |
| Bench test tool | Multimeter in continuity mode (also needed to identify `COM`/`NO`/`NC`), or an LED with a 330 Ω resistor |
| 20x4 I2C LCD *(Phase 2 only)* | PCF8574 I2C backpack (`0x27` or `0x3F`, **UNCONFIRMED** until scanned) |

---

## b. Wiring Table

This table matches [docs/wiring.svg](docs/wiring.svg). Do not use `D3`, `D4`, or `D8` (ESP8266 boot strapping pins). Do not connect anything to the relay `NC` terminal.

**Phase 1 (Relay — wire this first):**

| From | To | Wire Colour (Diagram) | Side of Isolation Barrier | Notes |
| --- | --- | --- | --- | --- |
| USB Power Source (5V Standby) | NodeMCU Micro-USB | Slate | Low-voltage side | **UNCONFIRMED** power source until tested |
| NodeMCU `VIN` | Relay `VCC` | Red | Low-voltage side | 5V from USB |
| NodeMCU `GND` | Relay `GND` | Black | Low-voltage side | Common ground for MCU and relay coil |
| NodeMCU `D5` (GPIO14) | Relay `IN` | Blue | Low-voltage side | Active-low open-drain (`inverted: true`, `open_drain: true`) |
| Relay `COM` | Motherboard `PWR_SW` pin 1 | Green | Isolated dry-contact side | **UNCONFIRMED** header pin position — check motherboard manual |
| Relay `NO` | Motherboard `PWR_SW` pin 2 | Amber | Isolated dry-contact side | **UNCONFIRMED** header pin position — check motherboard manual |
| Relay `NC` | *Unused* | — | Isolated dry-contact side | Leave disconnected |

**Phase 2 (20x4 I2C LCD — connect only after Phase 1 bench test passes):**

| From | To | Wire Colour (Diagram) | Notes |
| --- | --- | --- | --- |
| NodeMCU `VIN` | LCD `VCC` | Red (dashed) | 5V from USB (shared rail with relay `VCC`) |
| NodeMCU `GND` | LCD `GND` | Black (dashed) | Ground (shared rail with relay `GND`) |
| NodeMCU `D6` (GPIO12) | LCD `SDA` | Teal (dashed) | I2C data (50 kHz) |
| NodeMCU `D7` (GPIO13) | LCD `SCL` | Purple (dashed) | I2C clock (50 kHz) |

**Isolation note:** The relay contacts are galvanically isolated from the relay coil. However, the NodeMCU has no shared ground with the PC **only** if powered from a separate 5V USB wall charger. If powered from a motherboard USB port, the NodeMCU ground is tied to PC ground (the relay contacts remain safe and isolated).

`PWR_SW` is a plain momentary switch; polarity does not matter.

---

## c. Standby Power Test

The NodeMCU must stay powered while the PC is shut down.

1. Shut the PC down completely (leave the PSU switched on at the wall).
2. Plug a phone into the motherboard USB port you plan to use.
3. If the phone charges, that port supplies 5V standby power and can power the NodeMCU.
4. If the phone does not charge, check BIOS ErP / USB standby settings or power the NodeMCU from a separate 5V USB wall charger instead.

Until you run this test, the USB power source remains **UNCONFIRMED**.

---

## d. First Flash

Because the Docker Ubuntu VM cannot access USB devices, compile on the VM and flash from your laptop in Chrome. Keep the LCD disconnected and flash Phase 1 ([esphome/pc-power.yaml](esphome/pc-power.yaml)) first.

1. On the Ubuntu VM, copy the example secrets file and fill in real values:
   ```bash
   cp esphome/secrets.yaml.example esphome/secrets.yaml
   ```
   Generate a 32-byte base64 key for `api_encryption_key` with `openssl rand -base64 32`.
2. Start ESPHome:
   ```bash
   docker compose up -d
   ```
3. Open the ESPHome dashboard at `http://<VM-IP>:6052`.
4. Locate `pc-power`, open its menu, and select **Install** → **Manual download**.
5. Choose the **Legacy format** `.bin` for ESP8266 and save it to your laptop.
6. Connect the NodeMCU to your laptop using a micro-USB **data** cable.
7. Open Chrome and go to `https://web.esphome.io/`.
8. Click **Connect**, select the NodeMCU serial port (CP2102 or CH340), click **Install**, and select the downloaded `.bin` file.
9. Wait for the flash to finish, then confirm the NodeMCU joins your Wi-Fi network and its web page loads on port 80 with your basic auth credentials.

Future firmware updates can be pushed wirelessly (OTA) straight from the ESPHome dashboard.

---

## e. Bench Test Before Connecting to the PC

Do **not** connect the relay to the motherboard yet. Wire only the low-voltage side (`VIN`→`VCC`, `GND`→`GND`, `D5`→`IN`).

### 1. Identify `COM`, `NO`, and `NC` with a multimeter

Do not guess the screw terminals from silkscreen markings alone. On most JQC-3FF-S-Z modules the middle terminal is `COM`, but verify it first:

1. With the relay **unpowered**, test all three pairs of screw terminals in continuity mode. Exactly one pair beeps: that pair is **`COM` and `NC`**.
2. Power the NodeMCU, open the web UI, trigger **PC Force Off** (6 seconds gives you time to probe), and test pairs again. Now the pair that beeps is **`COM` and `NO`**.
3. The terminal present in both pairs is **`COM`**. The terminal that only beeps while triggered is **`NO`**. Mark `NC` and leave it unused — wiring `NC` holds the PC power button down permanently.

### 2. Verify boot and button behaviour

Connect `COM` and `NO` to your multimeter in continuity mode (or an LED + 330 Ω resistor test loop):

1. Power on the NodeMCU. Confirm the relay does **not** click at boot and `COM`–`NO` stays open (no beep).
2. Click **PC Power**. Confirm the relay clicks firmly once, closes `COM`–`NO` for 500 ms, and opens again.
3. Confirm the relay stays off while idle.
4. Click **PC Force Off**. Confirm the relay closes for 10 seconds and opens again.
5. **Active-low relay check:** If the relay's green LED stays ON at idle (and turns off when you unplug `IN`), your relay module is active-low. Use `inverted: true` with `mode: { output: true, open_drain: true }` on `D5` (already configured in [esphome/pc-power.yaml](esphome/pc-power.yaml)) so `IN` floats cleanly when OFF and pulls to GND when ON.
6. **Power supply note:** Power the NodeMCU from a separate 5V USB wall charger rather than a motherboard USB port to avoid +5V/+5VSB shutdown brownouts and maintain full galvanic isolation from the PC.

---

## f. Connect to the PWR_SW Pins

Proceed only after the bench test passes completely.

1. Shut down the PC and switch off the PSU at the back of the case.
2. Unplug the NodeMCU from USB.
3. Confirm the exact `PWR_SW` pin locations in your motherboard manual (**UNCONFIRMED** until you verify your motherboard model).
4. Connect Relay `COM` to `PWR_SW` pin 1 and Relay `NO` to `PWR_SW` pin 2. Leave `NC` disconnected.
5. Keep the case power button disconnected, or use a 2-pin splitter if you want both the case button and relay connected in parallel.
6. Switch the PSU back on, power the NodeMCU from your tested standby USB source, and test **PC Power** from the web UI.

---

## g. Remote Access (Tailscale)

Never port-forward the NodeMCU to the internet.

1. In your router, create a **DHCP reservation** for the NodeMCU's MAC address so its LAN IP never changes (IP and subnet CIDR are **UNCONFIRMED** until set on your router).
2. On the Docker Ubuntu VM, advertise your LAN subnet over Tailscale (replace `192.168.1.0/24` with your actual LAN subnet):
   ```bash
   sudo tailscale up --advertise-routes=192.168.1.0/24
   ```
   If IP forwarding is not yet enabled on the Ubuntu VM, enable it first:
   ```bash
   echo 'net.ipv4.ip_forward = 1' | sudo tee -a /etc/sysctl.d/99-tailscale.conf
   sudo sysctl -p /etc/sysctl.d/99-tailscale.conf
   ```
3. Open the Tailscale admin console, find the Ubuntu VM under **Machines**, open **Edit route settings**, and approve the advertised LAN subnet route.
4. On your phone, turn on Tailscale (over mobile data to test remote access) and open `http://<NodeMCU-LAN-IP>/` in your browser. Log in with your `web_server` credentials.

---

## h. Troubleshooting

| Symptom | Likely Cause | Fix |
| --- | --- | --- |
| Relay clicks at boot | Relay module is active-low, or wrong GPIO pin used | Confirm `IN` is on `D5` (not `D3`, `D4`, or `D8`), confirm `early_pin_init: false` is set, and flip `inverted: true` in [esphome/pc-power.yaml](esphome/pc-power.yaml) if the relay is active-low. |
| Relay LED lights but no firm click (or chatters) | 5V relay module does not trigger reliably from 3.3V logic on `IN` | Swap in your spare relay module and re-run the bench test. |
| PC does not react (or turns off immediately) | Wrong motherboard header pins, `NC` wired instead of `NO`, loose screw terminal, or inverted relay | Re-check `PWR_SW` pins in the motherboard manual, re-verify `COM`/`NO` with a multimeter, and confirm `NC` is disconnected. |
| Web page unreachable over Tailscale | Subnet route not approved, IP forwarding off on VM, NodeMCU IP changed, or NodeMCU lost power when PC shut down | Approve the subnet route in the Tailscale admin console, verify `net.ipv4.ip_forward = 1` on the VM, check the DHCP reservation, and confirm standby 5V power. |
| Board will not flash | Charge-only USB cable, missing USB-serial driver (CP2102/CH340), wrong browser, or wrong binary format | Use a micro-USB data cable, install the CP2102 or CH340 driver on your laptop, use Chrome at `web.esphome.io`, and download the **Legacy format** `.bin` for ESP8266. Hold `FLASH` while plugging in if needed. |
| Phase 2 LCD lit but blank | Contrast potentiometer misadjusted, or wrong I2C address (`0x27` vs `0x3F`) | Turn the blue potentiometer on the I2C backpack with a small screwdriver. Check ESPHome boot logs (`scan: true`) for the detected I2C address and update `address:` if it is `0x3F`. |

---

## Phase 2: Optional 20x4 I2C LCD & PC Online Status

Enable this **only after** Phase 1 passes the bench test and controls your PC reliably.

### 1. Wire the LCD
Connect `VIN`→`VCC`, `GND`→`GND`, `D6`→`SDA`, and `D7`→`SCL` (see section b and [docs/wiring.mmd](docs/wiring.mmd)).

**Hardware caveat:** Most 5V I2C LCD backpacks pull `SDA` and `SCL` up to 5V, while the ESP8266 is a 3.3V chip. In practice this usually works for hobby builds, but it is out of spec. The proper fix is an I2C level shifter or removing the two pull-up resistors on the backpack.

### 2. Flash Phase 2 firmware (OTA)
1. Copy your confirmed `inverted` setting (`false` or `true`) from `esphome/pc-power.yaml` into [esphome/pc-power-phase2-lcd.yaml](esphome/pc-power-phase2-lcd.yaml).
2. Replace `esphome/pc-power.yaml` with `esphome/pc-power-phase2-lcd.yaml` and install via OTA from the ESPHome dashboard.
3. Check the ESPHome logs for the I2C scan address (`0x27` or `0x3F`, **UNCONFIRMED** until scanned) and adjust the blue contrast pot if the screen is lit but blank.

### 3. PC Online Status (Option 1: Docker VM port check)
Because the ESP8266 cannot tell on its own whether the PC is on, [scripts/check-pc-online.sh](scripts/check-pc-online.sh) runs on your Ubuntu Docker VM every minute and checks an open TCP port on your PC (such as RDP `3389` or SSH `22`; do not use ICMP ping on Windows).

1. Edit `ESP`, `PC`, `PORT`, `WEB_USER`, and `WEB_PASS` in [scripts/check-pc-online.sh](scripts/check-pc-online.sh) (all currently **UNCONFIRMED** placeholders).
2. Make it executable and add it to `crontab -e` on the Ubuntu VM:
   ```bash
   chmod +x scripts/check-pc-online.sh
   # Add to crontab -e:
   * * * * * /path/to/scripts/check-pc-online.sh
   ```

**Honest limits of Option 1:**
- Reports network reachability, not power state. A PC that is booting or asleep shows as `OFFLINE`.
- If the Ubuntu Docker VM goes down, the LCD continues showing the last reported state.

**Future Option 2 (True power state, extra parts required):** Add a `PC817` optocoupler and a 1.5 kΩ–2 kΩ resistor from the motherboard power LED header to a free GPIO such as NodeMCU `D1` or `D2` (`INPUT_PULLUP`, `inverted: true`, `delayed_on: 50ms`), since `D5` is used by the relay and `D6`/`D7` are used by the LCD.

---

## Phase 3: Home Assistant & Free Google Assistant Voice Control

Control the PC from anywhere (phone or Google Nest Hub) using a free self-hosted Home Assistant + Google Home Developer Console **Cloud-to-cloud** integration in **Test** mode (no Nabu Casa subscription required).

### Safety Rules
- Always set `expose_by_default: false` and expose **only** `switch.pc` (500 ms press).
- **Never** expose `button.pc_power_pc_force_off` (10 s hard power-off) to voice assistants.
- Guard `turn_on` / `turn_off` with `binary_sensor.pc_online_status` so saying `"turn on PC"` while the PC is already running does not press `PWR_SW` and shut it down.

### Setup
1. Add the auto-discovered **PC Power** (`ESPHome`) device in Home Assistant using `api_encryption_key` from your local `esphome/secrets.yaml`.
2. Expose Home Assistant over HTTPS via a reverse proxy (e.g., Nginx Proxy Manager over Tailscale with **Websockets Support** enabled).
   - *Home Assistant 2026.12+ note:* HTTP reverse-proxy settings (`use_x_forwarded_for: true`, `trusted_proxies: ["100.64.0.0/10"]`) are stored in `.storage/http` after initial migration rather than `configuration.yaml`.
3. Copy the templates from [homeassistant/configuration.yaml.example](homeassistant/configuration.yaml.example) and [homeassistant/automations.yaml.example](homeassistant/automations.yaml.example) into your Home Assistant config directory, replacing `YOUR_PC_TAILSCALE_OR_LAN_IP` and `YOUR_GOOGLE_PROJECT_ID`.
   - `automations.yaml.example` also syncs `binary_sensor.pc_online_status` to `switch.pc_power_pc_online` so Line 1 of the 20x4 LCD updates `PC: ONLINE` / `OFFLINE` automatically without needing `crontab`.
4. In the [Google Home Developer Console](https://console.home.google.com/projects), create a free **Cloud-to-cloud** integration (keep in **Test** mode — do not publish):
   - **OAuth client ID:** `https://oauth-redirect.googleusercontent.com/r/YOUR_GOOGLE_PROJECT_ID`
   - **Client secret:** any random string (Home Assistant does not check it)
   - **Authorization URL:** `https://YOUR_HA_DOMAIN/auth/authorize`
   - **Token URL:** `https://YOUR_HA_DOMAIN/auth/token`
   - **Fulfillment URL:** `https://YOUR_HA_DOMAIN/api/google_assistant`
5. Link `[test] <Your Integration Name>` in the Google Home app (**Devices → + Add → Works with Google Home**), assign **PC** to a room, and ensure your PC's OS power-button action is set to **Shut down / Power Off** (not Sleep or Do nothing).
