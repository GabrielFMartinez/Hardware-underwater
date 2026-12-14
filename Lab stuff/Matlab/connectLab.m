function lab = connectLab(action)
%CONNECTLAB Open VISA connections to all lab instruments and print *IDN?.
%   lab = connectLab() returns a struct with fields dmm, awg, scope, psu.
%   Connections are cached: calling connectLab again (from any script)
%   reuses the open ones instead of failing with "Creating a second device
%   ... is not supported".
%
%   connectLab("reset") closes all cached connections.
%
%   PSU (USB) care:
%     - Before switching the SPD3303C off, run connectLab("reset") so its
%       VISA connection closes cleanly; this keeps Windows from dropping
%       the USBTMC enumeration.
%     - If the PSU still fails to connect ("Resource string is invalid or
%       resource was not found"), re-plug its USB cable while the supply is
%       powered ON, then run lab = connectLab(); again. A hint is printed
%       whenever the PSU fails.
%
%   Addresses (PC Ethernet = 192.168.1.100 / 255.255.255.0):
%     DMM   Rigol DM858        192.168.1.101  raw socket, port 5025 (no VXI-11)
%     AWG   Siglent SDG1022X+  192.168.1.2    VXI-11
%     Scope Siglent SDS812X HD 192.168.1.102  VXI-11
%     PSU   Siglent SPD3303C   USB (USBTMC)   needs short pauses between commands

    % The open connections are kept on the MATLAB root object (groot), not in
    % a persistent variable: persistent variables are wiped whenever this
    % file is edited or "clear functions" runs, which would make connectLab
    % forget connections that are still open.
    cache = getappdata(groot, "connectLabCache");
    if isempty(cache)
        cache = struct();
    end

    if nargin > 0 && action == "reset"
        names = fieldnames(cache);
        for k = 1:numel(names)
            if isvalid(cache.(names{k}))
                delete(cache.(names{k}));
            end
        end
        cache = struct();
        setappdata(groot, "connectLabCache", cache);
        lab = cache;
        disp("All lab connections closed.")
        return
    end

    resources = struct( ...
        "dmm",   "TCPIP0::192.168.1.101::5025::SOCKET", ...
        "awg",   "TCPIP0::192.168.1.2::INSTR", ...
        "scope", "TCPIP0::192.168.1.102::INSTR", ...
        "psu",   "USB0::0xF4EC::0x1430::SPD3EGGQ901407::0::INSTR");

    names = fieldnames(resources);
    for k = 1:numel(names)
        name = names{k};
        % 1) Try the cached connection. After an instrument is power-cycled
        %    it is stale, so on any error close it and open a fresh one.
        if isfield(cache, name)
            try
                fprintf("%-6s OK   %s\n", name, identify(cache.(name), name));
                continue
            catch
                try delete(cache.(name)); catch, end
                cache = rmfield(cache, name);
            end
        end
        % 2) Open a new connection.
        try
            dev = visadev(resources.(name));
            if contains(resources.(name), "SOCKET")
                configureTerminator(dev, "LF");
            end
            fprintf("%-6s OK   %s\n", name, identify(dev, name));
            cache.(name) = dev;
        catch err
            fprintf("%-6s FAIL %s\n", name, err.message);
            if name == "psu" && ~contains(err.message, "second device")
                fprintf("       -> PSU not found: with the supply powered ON, unplug its USB cable for ~5 s, plug it back in, then run lab = connectLab(); again.\n");
                fprintf("       -> Before switching the supply off, run connectLab('reset') first.\n");
            end
            if contains(err.message, "second device")
                fprintf("       -> An older connection is still held by a workspace variable (e.g. dmm, psu, lab).\n");
                fprintf("          Delete it, e.g. delete(dmm); clear dmm  - or restart MATLAB - then run connectLab again.\n");
            end
        end
    end
    setappdata(groot, "connectLabCache", cache);
    lab = cache;
end

function idn = identify(dev, name)
%IDENTIFY Send *IDN? and return the reply; errors if the device does not answer.
    dev.Timeout = 5;
    flush(dev);
    writeline(dev, "*IDN?");
    if name == "psu"
        pause(0.1);  % SPD3303C is slow to process commands
    end
    idn = strtrim(readline(dev));
    if idn == ""
        error("connectLab:noReply", "No reply to *IDN?");
    end
end
