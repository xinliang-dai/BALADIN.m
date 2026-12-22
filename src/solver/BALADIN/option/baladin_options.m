function opt = baladin_options(varargin)
% baladin_options - Configure the serial BALADIN solver.
% ::
%
%   opt = baladin_options()
%   opt = baladin_options('name', value, ...)
%   opt = baladin_options(overrides)
%
%   Pass name/value pairs or a scalar struct. Unspecified options use
%   the defaults below. Pass the returned struct to run_distopf.
%
%     print_level      1         0 for silent, 1 for summary, 5 for iterations
%     tol              1.00E-06  Scaled KKT stopping tolerance
%     feasibility_tol  5.00E-05  Maximum accepted network violation in p.u.
%     max_iter         200       Maximum number of BALADIN iterations
%     start            'flat'    Unit voltage, or 'case' for input VM and VA
%     mu0              0.1       Initial barrier parameter
%     rho              1         Local proximal penalty
%     boundary_weight  100       Proximal weight on shared voltage components
%     gmax             1         Initial derivative scaling threshold
%
%   This struct sets max_iter explicitly. To let run_distopf use 500
%   above 1,000 in-service buses, pass a struct without max_iter.
%
%   Level 5 prints one row per BALADIN iteration and a final summary.
%   The older 'verbose' inputs 0, 1 and 2 map to levels 0, 1 and 5.
%   Use a positive integer for max_iter, 1.00E-12 <= tol < 1 and
%   0 < mu0 < 1. Use finite positive values for feasibility_tol,
%   rho, boundary_weight and gmax.
%
%   Example
%     opt = baladin_options('print_level', 5, 'max_iter', 80);
%     [results, flag] = run_distopf('case9', opt);
%
% See also run_distopf.

opt = struct('print_level', 1, 'tol', 1e-6, 'feasibility_tol', 5e-5, ...
    'max_iter', 200, 'start', 'flat', ...
    'mu0', 0.1, 'rho', 1, 'boundary_weight', 100, 'gmax', 1);
if nargin == 1 && isstruct(varargin{1}) && isscalar(varargin{1})
    args = [fieldnames(varargin{1}) struct2cell(varargin{1})]';
    varargin = args(:);
end
if mod(numel(varargin), 2)
    error('baladin:option', 'Use a scalar options struct or name/value pairs.');
end
for k = 1:2:numel(varargin)
    name = varargin{k};
    if isstring(name) && isscalar(name), name = char(name); end
    if ~ischar(name) || ~isrow(name) || ~(isfield(opt, name) || strcmp(name, 'verbose'))
        error('baladin:option', 'Unknown option. See help baladin_options.');
    end
    value = varargin{k+1};
    if strcmp(name, 'start')
        if isstring(value) && isscalar(value), value = char(value); end
        if ~ischar(value) || ~isrow(value) || ~any(strcmp(value, {'flat', 'case'}))
            error('baladin:option', 'start must be ''flat'' or ''case''.');
        end
    else
        if ~isnumeric(value) || ~isscalar(value) || ~isreal(value) || ~isfinite(value)
            error('baladin:option', '%s must be a finite real scalar.', name);
        end
        value = double(value);
        switch name
            case 'print_level'
                ok = ismember(value, [0 1 5]);
            case 'verbose'
                % Normalize old name/value pairs and saved options once.
                % Keep a single field when the driver parses opt again.
                ok = ismember(value, [0 1 2]);
                if ok
                    name = 'print_level';
                    if value == 2, value = 5; end
                end
            case 'max_iter'
                ok = value >= 1 && value == fix(value);
            case 'tol'
                ok = value >= 1e-12 && value < 1;
            case 'mu0'
                ok = value > 0 && value < 1;
            otherwise
                ok = value > 0;
        end
        if ~ok, error('baladin:option', 'Value out of range for %s.', name); end
    end
    opt.(name) = value;
end
end
