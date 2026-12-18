function obj = relax_angle_limit(obj,val)
    % relax_angle_limit - Set a common voltage magnitude band in p.u.
    %
    %   obj = obj.relax_angle_limit()
    %   obj = obj.relax_angle_limit(val)
    %
    %   The historical method name refers to angles, but the method sets
    %   VMIN and VMAX on every bus. Branch angle limits stay unchanged.
    %   The default band is [0.9, 1.1] p.u. Use val = 0.05 for [0.95, 1.05].
    %
    % See also MatPowerCasefile.remove_angle_limit, idx_bus.

    [~, ~, ~, ~, ~, ~, ~, ~, ~, ~, ~, ~, ~, ~, ~, VMAX, VMIN] = idx_bus;
    if nargin<2
        val = 0.1;
    elseif ~isnumeric(val) || ~isscalar(val) || ~isreal(val) || ...
            ~isfinite(val) || val>0.5 || val<=0
        warning('baladin:voltageBand', ...
            'Expected a half-width in (0, 0.5] p.u. Voltage limits are unchanged.');
        return
    end

    % Center the new band on the nominal voltage. This replaces each
    % previous bound, including any fixed magnitude at a particular bus.
    obj.bus(:,VMAX) = 1+val;
    obj.bus(:,VMIN) = 1-val;
end
