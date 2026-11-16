function dydt = orbit_dynamics(t, y, mu, RE, J2, B, denc_func, UT0)
% orbit_dynamics - Правая часть ОДУ (гравитация + J2 + атмосферное сопротивление)
%
% Вход:
%   t         - время (с)
%   y         - [x; y; z; vx; vy; vz] (км, км/с)
%   mu, RE, J2, B - параметры
%   denc_func - указатель на твою функцию denc(h_meters, seconds)
%   UT0       - начальное UT в секундах (например, 43200 = полдень)

    r = y(1:3);
    v = y(4:6);
    
    r_mag = norm(r);
    h_km  = r_mag - RE;                    % высота в км

    % --- 1. Гравитация ---
    a_grav = -mu / r_mag^3 * r;

    % --- 2. J2 ---
    z = r(3);
    r2 = r_mag^2;
    factor = -1.5 * J2 * mu * RE^2 / r_mag^5;
    a_J2 = factor * [(1 - 5*(z^2/r2))*r(1);
                     (1 - 5*(z^2/r2))*r(2);
                     (3 - 5*(z^2/r2))*z ];

    % --- 3. Атмосферное сопротивление ---
    a_drag = [0; 0; 0];
    if h_km > 0 && h_km < 2000
        h_m = h_km * 1000;                 % переводим в метры
        UT_sec = mod(UT0 + t, 86400);      % текущее UT в секундах
        
        [~, rho_struct] = denc_func(h_m, UT_sec);
        rho = rho_struct(6);               % общая плотность
        
        v_mag = norm(v);
        if v_mag > 0.1 && rho > 0 
            % B [м^2/кг] и rho [кг/м^3] заданы в СИ, а скорость — в км/с.
            % a[м/с^2] = 0.5*B*rho*(1000*v)^2, значит a[км/с^2] = 0.5*B*rho*v^2*1000.
            % Без множителя 1000 торможение занижается в 1000 раз и не влияет ни на что.
            a_drag = -0.5 * B * rho * v_mag * v * 1000;
        end
    end

    a_total = a_grav + a_J2 + a_drag;
    dydt = [v; a_total];
end