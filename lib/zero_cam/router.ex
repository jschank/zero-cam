defmodule ZeroCam.Router do
  use Plug.Router

  # Pipeline: Match incoming requests and dispatch them to the correct block
  plug(:match)
  plug(:dispatch)

  # Route definitions
  get "/" do
    send_resp(conn, 200, "Pi0 Web Server is Running!")
  end

  get "/status" do
    # You could read GPIO or system info here
    send_resp(conn, 200, "System OK")
  end

  get "/snap" do
    {image_binary, 0} = System.cmd("rpicam-still", ["-o", "-", "--nopreview", "--immediate"])

    conn
    |> put_resp_content_type("image/jpeg")
    |> send_resp(200, image_binary)
  end

  get "/watch" do
    conn =
      conn
      |> put_resp_header("content-type", "multipart/x-mixed-replace; boundary=frame")
      |> send_chunked(200)

    # Start rpicam-vid and pipe its stdout into Elixir
    command = "rpicam-vid -t 0 --codec mjpeg --width 640 --height 480 --framerate 15 --nopreview -o -"
    port = Port.open({:spawn, command}, [:binary, :exit_status])

    # Loop to read chunks from the camera and send them to the web client
    stream_loop(conn, port)

    conn
  end

  get "/vlc" do
  html_content = """
  <html>
    <body>
      <h1>ZeroCam Live Stream</h1>
      <p>To watch the low-latency stream, open VLC and use this URL:</p>
      <code>tcp/h264://#{conn.host}:8554</code>
    </body>
  </html>
  """

  conn
  |> put_resp_content_type("text/html")
  |> send_resp(200, html_content)
end


  defp stream_loop(conn, port) do
    receive do
      {^port, {:data, binary}} ->
        # 1. Define the boundary headers for the browser
        header = "--frame\r\nContent-Type: image/jpeg\r\n\r\n"
        footer = "\r\n"

        # 2. Wrap the binary data and send it as a chunk
        case chunk(conn, header <> binary <> footer) do
          {:ok, conn} ->
            stream_loop(conn, port)

          {:error, :closed} ->
            Port.close(port)
            conn
        end
    after
      # Safety timeout if camera stops sending data
      10_000 ->
        Port.close(port)
        conn
    end
  end

  # Catch-all for unknown routes
  match _ do
    send_resp(conn, 404, "Page Not Found")
  end
end
