defmodule ZeroCam.CameraService do
  use GenServer
  require Logger

  def start_link(_opts), do: GenServer.start_link(__MODULE__, :ok, name: __MODULE__)

  def init(:ok) do
    # Trap exits so we can handle the Port closing gracefully
    Process.flag(:trap_exit, true)

    # Start rpicam-vid listening on 8554
    # --inline is required for VLC to decode the stream if it joins late
    # cmd = "rpicam-vid -t 0 --inline --listen -o tcp://0.0.0.0:8554 --width 1280 --height 720 --nopreview"
    cmd = "rpicam-vid -t 0 --codec h264 --inline --listen -o tcp://0.0.0.0:8554 --width 1280 --height 720 --framerate 25 --bitrate 4000000 --denoise cdn_off --nopreview"

    port = Port.open({:spawn, cmd}, [:binary])
    Logger.info("CameraService started rpicam-vid on port 8554")

    {:ok, %{port: port}}
  end

  # This is triggered when rpicam-vid exits (e.g., when VLC disconnects)
  def handle_info({:EXIT, _port, _reason}, state) do
    Logger.warning("rpicam-vid exited (client likely disconnected). Restarting GenServer...")
    # Stop the GenServer; the Supervisor will restart it and init/1 will run again
    {:stop, :normal, state}
  end

  def terminate(_reason, %{port: port}) do
    Port.close(port)
  end
end
