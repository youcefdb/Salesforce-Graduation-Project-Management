import { REFRESH_DOMAIN, subscribeRefresh, publishRefresh } from 'c/portalRefreshBus';

describe('c-portal-refresh-bus', () => {
    it('notifies matching domain subscribers once per publish and cleans up on unsubscribe', () => {
        const subjectSpy = jest.fn();
        const profileSpy = jest.fn();

        const unsubSubj = subscribeRefresh(
            [REFRESH_DOMAIN.SUBJECTS, REFRESH_DOMAIN.PROPOSALS],
            subjectSpy
        );
        const unsubProf = subscribeRefresh([REFRESH_DOMAIN.PROFILE], profileSpy);

        publishRefresh([REFRESH_DOMAIN.SUBJECTS, REFRESH_DOMAIN.PROPOSALS]);
        expect(subjectSpy).toHaveBeenCalledTimes(1);
        expect(profileSpy).not.toHaveBeenCalled();

        publishRefresh([REFRESH_DOMAIN.PROFILE]);
        expect(profileSpy).toHaveBeenCalledTimes(1);

        unsubSubj();
        unsubProf();

        publishRefresh([REFRESH_DOMAIN.SUBJECTS, REFRESH_DOMAIN.PROFILE]);
        expect(subjectSpy).toHaveBeenCalledTimes(1);
        expect(profileSpy).toHaveBeenCalledTimes(1);
    });
});
