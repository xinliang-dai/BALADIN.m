function Ybus = create_admittance_matrix(obj)
    % create_admittance_matrix - Build the sparse nodal admittance matrix.
    %
    %   Ybus = obj.create_admittance_matrix()
    %
    %   Bus numbers must be consecutive and match the rows of obj.bus.
    %   For a complex voltage column V in that order, the per-unit current
    %   is Ybus*V and the complex power injection is V.*conj(Ybus*V).
    %
    % See also makeYbus, MatPowerCasefile.external_to_internal.

    % MATPOWER includes shunts, charging, status, tap ratios and phase
    % shifts. In a regional network the matrix also includes copy buses.
    % The OPF selects the core rows after evaluating the currents.
    Ybus = makeYbus(obj);
end
